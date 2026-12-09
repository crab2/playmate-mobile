import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json_codec.dart';

final RegExp _sha256Pattern = RegExp(r'^[a-f0-9]{64}$');

class MemeSticker {
  const MemeSticker({
    required this.id,
    required this.title,
    required this.url,
    required this.sha256,
    required this.mimeType,
    required this.sizeBytes,
    required this.favorited,
  });

  final String id;
  final String title;
  final String url;
  final String sha256;
  final String mimeType;
  final int sizeBytes;
  final bool favorited;

  MemeSticker copyWith({bool? favorited}) => MemeSticker(
    id: id,
    title: title,
    url: url,
    sha256: sha256,
    mimeType: mimeType,
    sizeBytes: sizeBytes,
    favorited: favorited ?? this.favorited,
  );
}

/// 校验公共表情包媒体地址，与 PC 客户端 `getMemeStickerMediaUrl` 一致：
/// 仅允许无凭据、无 query、无 hash 的 HTTPS 地址，且路径为 `/chat-attachment/stickers/<sha256>.<ext>`。
String? trustedMemeStickerMediaUrl(MemeSticker sticker) {
  final raw = sticker.url.trim();
  if (raw.isEmpty || !_sha256Pattern.hasMatch(sticker.sha256)) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null) return null;
  if (uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    return null;
  }
  final expectedPath = RegExp(
    '/chat-attachment/stickers/${RegExp.escape(sticker.sha256)}\\.(png|jpe?g|gif|webp)\$',
    caseSensitive: false,
  );
  if (!expectedPath.hasMatch(uri.path)) return null;
  return uri.toString();
}

typedef StickerFavoriteChange = ({String stickerId, bool favorited});

class MemeStickerRepository {
  MemeStickerRepository(this._api);

  static const int pageSize = 20;
  static const int _maxCachePages = 100;
  static const Duration _cacheTtl = Duration(hours: 1);

  final ApiClient _api;
  final LinkedHashMap<String, ({DateTime at, PageResult<MemeSticker> page})>
  _cache = LinkedHashMap();
  final Map<String, Future<PageResult<MemeSticker>>> _pending = {};
  final StreamController<StickerFavoriteChange> _favoriteChanges =
      StreamController<StickerFavoriteChange>.broadcast();
  int _scope = 0;

  Stream<StickerFavoriteChange> get favoriteChanges => _favoriteChanges.stream;

  void clearCache() {
    _scope++;
    _cache.clear();
    _pending.clear();
  }

  String _cacheKey({
    required String keyword,
    required int pageNo,
    required bool favoriteOnly,
  }) => jsonEncode({
    'keyword': keyword.trim(),
    'pageNo': pageNo < 1 ? 1 : pageNo,
    'pageSize': pageSize,
    'favoriteOnly': favoriteOnly,
  });

  PageResult<MemeSticker>? getCachedPage({
    String keyword = '',
    int pageNo = 1,
    bool favoriteOnly = false,
  }) {
    final key = _cacheKey(
      keyword: keyword,
      pageNo: pageNo,
      favoriteOnly: favoriteOnly,
    );
    final entry = _cache[key];
    if (entry == null) return null;
    if (DateTime.now().difference(entry.at) >= _cacheTtl) {
      _cache.remove(key);
      return null;
    }
    _cache.remove(key);
    _cache[key] = entry;
    return entry.page;
  }

  Future<PageResult<MemeSticker>> getPage({
    String keyword = '',
    int pageNo = 1,
    bool favoriteOnly = false,
    bool refresh = false,
  }) async {
    final safePage = pageNo < 1 ? 1 : pageNo;
    final trimmedKeyword = keyword.trim();
    if (!refresh) {
      final cached = getCachedPage(
        keyword: trimmedKeyword,
        pageNo: safePage,
        favoriteOnly: favoriteOnly,
      );
      if (cached != null) return cached;
    }
    final key = _cacheKey(
      keyword: trimmedKeyword,
      pageNo: safePage,
      favoriteOnly: favoriteOnly,
    );
    final owner = _scope;
    final inFlight = !refresh ? _pending[key] : null;
    if (inFlight != null) return inFlight;

    final task = () async {
      final dto = asJsonMap(
        await _api.get<dynamic>(
          '/client/chat/sticker/page',
          query: {
            'keyword': trimmedKeyword,
            'pageNo': safePage,
            'pageSize': pageSize,
            'favoriteOnly': favoriteOnly,
          },
        ),
      );
      final rawList = dto['list'];
      final items = rawList is List
          ? rawList
                .whereType<Map>()
                .map((row) => _mapSticker(asJsonMap(row)))
                .where((item) => item.id.isNotEmpty)
                .toList()
          : const <MemeSticker>[];
      final result = PageResult<MemeSticker>(
        list: items,
        total: asInt(dto['total'], items.length),
      );
      if (owner == _scope) {
        _cache.remove(key);
        _cache[key] = (at: DateTime.now(), page: result);
        while (_cache.length > _maxCachePages) {
          _cache.remove(_cache.keys.first);
        }
      }
      return result;
    }();
    _pending[key] = task;
    try {
      return await task;
    } finally {
      if (identical(_pending[key], task)) {
        _pending.remove(key);
      }
    }
  }

  Future<void> setFavorite(String stickerId, bool favorited) async {
    await _api.post<dynamic>(
      '/client/chat/sticker/favorite',
      body: {'stickerId': stickerId, 'favorited': favorited},
    );
    clearCache();
    if (!_favoriteChanges.isClosed) {
      _favoriteChanges.add((stickerId: stickerId, favorited: favorited));
    }
  }

  static String _recentKey(String userId) =>
      'playmate.memeSticker.recentSearches.${Uri.encodeComponent(userId)}';

  Future<List<String>> readRecentSearches(String userId) async {
    if (userId.trim().isEmpty) return const [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_recentKey(userId));
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<String>()
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toSet()
          .take(8)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<String>> rememberSearch(String userId, String keyword) async {
    final trimmed = keyword.trim();
    if (userId.trim().isEmpty || trimmed.isEmpty) {
      return readRecentSearches(userId);
    }
    final current = await readRecentSearches(userId);
    final next = [
      trimmed,
      ...current.where((item) => item != trimmed),
    ].take(8).toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_recentKey(userId), jsonEncode(next));
    } catch (_) {
      // 本地偏好不可写不影响搜索。
    }
    return next;
  }

  Future<void> clearRecentSearches(String userId) async {
    if (userId.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_recentKey(userId));
    } catch (_) {
      // 本地偏好不可写不影响搜索。
    }
  }

  MemeSticker _mapSticker(Map<String, dynamic> dto) {
    return MemeSticker(
      id: asId(dto['id']),
      title: asString(dto['title'], '表情'),
      url: asString(dto['url']),
      sha256: asString(dto['sha256']).toLowerCase(),
      mimeType: asString(dto['mimeType'], 'image/png'),
      sizeBytes: asInt(dto['sizeBytes']),
      favorited: asBool(dto['favorited']),
    );
  }
}
