import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api/api_error.dart';
import '../../core/theme.dart';
import '../../features/chat/chat_presets.dart';
import '../../features/chat/meme_sticker_repository.dart';
import '../twitch_discovery_ui.dart';

enum _StickerTab { search, emoji, library }

/// 聊天表情与常用语面板，与 PC `MemeStickerPicker` 保持一致（搜索表情包 / Emoji 与常用语 / 我的表情）。
class ChatEmojiStickerPanel extends StatefulWidget {
  const ChatEmojiStickerPanel({
    super.key,
    required this.userId,
    required this.shortcuts,
    required this.onInsertText,
    this.repository,
    this.onSelectSticker,
    this.disabled = false,
  });

  final String userId;
  final List<String> shortcuts;
  final ValueChanged<String> onInsertText;
  final MemeStickerRepository? repository;
  final Future<void> Function(MemeSticker sticker)? onSelectSticker;
  final bool disabled;

  @override
  State<ChatEmojiStickerPanel> createState() => _ChatEmojiStickerPanelState();
}

class _ChatEmojiStickerPanelState extends State<ChatEmojiStickerPanel> {
  final TextEditingController _searchController = TextEditingController();
  _StickerTab _tab = _StickerTab.emoji;
  String _query = '';
  List<MemeSticker> _items = const [];
  List<String> _recent = const [];
  int _pageNo = 1;
  int _total = 0;
  bool _loading = false;
  String _error = '';
  String? _sendingId;
  String? _busyFavoriteId;
  int _requestId = 0;
  Timer? _debounce;
  StreamSubscription<StickerFavoriteChange>? _favoriteSub;

  @override
  void initState() {
    super.initState();
    _loadRecent();
    _bindFavoriteStream();
  }

  @override
  void didUpdateWidget(covariant ChatEmojiStickerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.repository != widget.repository) {
      _requestId++;
      _items = const [];
      _pageNo = 1;
      _total = 0;
      _error = '';
      _sendingId = null;
      _busyFavoriteId = null;
      _bindFavoriteStream();
      _loadRecent();
      if (_tab != _StickerTab.emoji) _loadPage();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _favoriteSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _bindFavoriteStream() {
    _favoriteSub?.cancel();
    _favoriteSub = widget.repository?.favoriteChanges.listen((change) {
      if (!mounted) return;
      setState(() {
        _items = _items
            .map(
              (item) => item.id == change.stickerId
                  ? item.copyWith(favorited: change.favorited)
                  : item,
            )
            .toList();
      });
      if (_tab == _StickerTab.library) {
        _loadPage(refresh: true);
      }
    });
  }

  Future<void> _loadRecent() async {
    final repo = widget.repository;
    if (repo == null || widget.userId.isEmpty) return;
    final recent = await repo.readRecentSearches(widget.userId);
    if (mounted) setState(() => _recent = recent);
  }

  void _changeTab(_StickerTab next) {
    if (_tab == next) return;
    setState(() {
      _tab = next;
      _pageNo = 1;
      _error = '';
      _items = const [];
    });
    if (next != _StickerTab.emoji) {
      _loadPage();
    }
  }

  void _onQueryChanged(String value, {bool immediate = false}) {
    setState(() {
      _query = value;
      _pageNo = 1;
    });
    if (_tab == _StickerTab.search) {
      _loadPage(debounce: !immediate && value.trim().isNotEmpty);
    }
  }

  void _loadPage({bool refresh = false, bool debounce = false}) {
    _debounce?.cancel();
    final repo = widget.repository;
    if (_tab == _StickerTab.emoji) {
      setState(() => _loading = false);
      return;
    }
    if (repo == null) {
      setState(() {
        _loading = false;
        _error = '当前会话暂不支持公共表情包';
      });
      return;
    }
    final requestId = ++_requestId;
    final keyword = _tab == _StickerTab.search ? _query.trim() : '';
    final favoriteOnly = _tab == _StickerTab.library;
    if (!refresh) {
      final cached = repo.getCachedPage(
        keyword: keyword,
        pageNo: _pageNo,
        favoriteOnly: favoriteOnly,
      );
      if (cached != null) {
        if (keyword.isNotEmpty) _rememberKeyword(keyword);
        _applyPage(cached.list, cached.total);
        return;
      }
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    Future<void> run() async {
      if (keyword.isNotEmpty) _rememberKeyword(keyword);
      try {
        final page = await repo.getPage(
          keyword: keyword,
          pageNo: _pageNo,
          favoriteOnly: favoriteOnly,
          refresh: refresh,
        );
        if (!mounted || requestId != _requestId) return;
        _applyPage(page.list, page.total);
      } catch (failure) {
        if (!mounted || requestId != _requestId) return;
        setState(() {
          _loading = false;
          _error = failure is ApiError ? failure.message : '表情加载失败';
        });
      }
    }

    if (debounce) {
      _debounce = Timer(const Duration(milliseconds: 500), () => unawaited(run()));
    } else {
      unawaited(run());
    }
  }

  void _applyPage(List<MemeSticker> list, int total) {
    final totalPages = (total / MemeStickerRepository.pageSize).ceil();
    final lastPage = totalPages < 1 ? 1 : totalPages;
    if (_pageNo > lastPage) {
      setState(() {
        _total = total;
        _pageNo = lastPage;
      });
      _loadPage();
      return;
    }
    setState(() {
      _items = list;
      _total = total;
      _loading = false;
      _error = '';
    });
  }

  Future<void> _rememberKeyword(String keyword) async {
    final repo = widget.repository;
    if (repo == null || widget.userId.isEmpty) return;
    final next = await repo.rememberSearch(widget.userId, keyword);
    if (mounted) setState(() => _recent = next);
  }

  Future<void> _clearRecent() async {
    final repo = widget.repository;
    setState(() => _recent = const []);
    if (repo != null && widget.userId.isNotEmpty) {
      await repo.clearRecentSearches(widget.userId);
    }
  }

  Future<void> _toggleFavorite(MemeSticker sticker) async {
    final repo = widget.repository;
    if (repo == null || _busyFavoriteId != null) return;
    setState(() {
      _busyFavoriteId = sticker.id;
      _error = '';
    });
    try {
      await repo.setFavorite(sticker.id, !sticker.favorited);
      if (!mounted) return;
      setState(() {
        _items = _items
            .map(
              (item) => item.id == sticker.id
                  ? item.copyWith(favorited: !sticker.favorited)
                  : item,
            )
            .toList();
      });
      if (_tab == _StickerTab.library) _loadPage(refresh: true);
    } catch (failure) {
      if (mounted) {
        setState(() {
          _error = failure is ApiError ? failure.message : '收藏操作失败';
        });
      }
    } finally {
      if (mounted) setState(() => _busyFavoriteId = null);
    }
  }

  Future<void> _selectSticker(MemeSticker sticker) async {
    if (_sendingId != null || widget.disabled || widget.onSelectSticker == null) {
      return;
    }
    setState(() {
      _sendingId = sticker.id;
      _error = '';
    });
    try {
      await widget.onSelectSticker!(sticker);
    } catch (failure) {
      if (mounted) {
        setState(() {
          _error = failure is ApiError ? failure.message : '表情发送失败';
        });
      }
    } finally {
      if (mounted) setState(() => _sendingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasStickerRepo =
        widget.repository != null && widget.onSelectSticker != null;
    final totalPages = (_total / MemeStickerRepository.pageSize).ceil();
    return Container(
      key: const Key('chat-emoji-panel'),
      height: 292,
      decoration: const BoxDecoration(
        color: TwitchDiscoveryColors.cardBg,
        border: Border(
          top: BorderSide(color: TwitchDiscoveryColors.pillBorder),
        ),
      ),
      child: Column(
        children: [
          if (hasStickerRepo) _buildTabBar(),
          Expanded(
            child: _tab == _StickerTab.emoji || !hasStickerRepo
                ? _buildEmojiAndShortcuts()
                : _buildStickerContent(totalPages),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    Widget tabButton(_StickerTab tab, IconData icon, String label, Key key) {
      final active = _tab == tab;
      return Expanded(
        child: InkWell(
          key: key,
          onTap: () => _changeTab(tab),
          child: Container(
            height: 40,
            decoration: BoxDecoration(
              color: active
                  ? TwitchDiscoveryColors.violet.withValues(alpha: .16)
                  : Colors.transparent,
              border: Border(
                bottom: BorderSide(
                  color: active ? OriginColors.signal : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: active ? OriginColors.signal : OriginColors.secondary,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    color: active ? Colors.white : OriginColors.secondary,
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: TwitchDiscoveryColors.pillBorder),
        ),
      ),
      child: Row(
        children: [
          tabButton(
            _StickerTab.search,
            Icons.search_rounded,
            '搜索表情包',
            const Key('sticker-tab-search'),
          ),
          tabButton(
            _StickerTab.emoji,
            Icons.sentiment_satisfied_alt_rounded,
            'Emoji',
            const Key('sticker-tab-emoji'),
          ),
          tabButton(
            _StickerTab.library,
            Icons.favorite_rounded,
            '我的表情',
            const Key('sticker-tab-library'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmojiAndShortcuts() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: chatEmojis.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 8,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1,
          ),
          itemBuilder: (context, index) {
            final emoji = chatEmojis[index];
            return Semantics(
              button: true,
              label: '输入表情 $emoji',
              child: Material(
                color: TwitchDiscoveryColors.pillBg,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: widget.disabled
                      ? null
                      : () => widget.onInsertText(emoji),
                  child: Center(
                    child: Text(emoji, style: const TextStyle(fontSize: 20)),
                  ),
                ),
              ),
            );
          },
        ),
        if (widget.shortcuts.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            '常用语',
            style: TextStyle(
              color: OriginColors.muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final shortcut in widget.shortcuts)
                Material(
                  color: TwitchDiscoveryColors.pillBg,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: widget.disabled
                        ? null
                        : () => widget.onInsertText(shortcut),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: TwitchDiscoveryColors.pillBorder,
                        ),
                      ),
                      child: Text(
                        shortcut,
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildStickerContent(int totalPages) {
    return Column(
      children: [
        if (_tab == _StickerTab.search)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: TextField(
              key: const Key('sticker-search-field'),
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onChanged: (value) => _onQueryChanged(value),
              onSubmitted: (value) => _onQueryChanged(value, immediate: true),
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: '搜索开心、无语、鼓掌…',
                hintStyle: const TextStyle(
                  color: OriginColors.muted,
                  fontSize: 12.5,
                ),
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: '清空搜索',
                        icon: const Icon(Icons.close_rounded, size: 16),
                        onPressed: () {
                          _searchController.clear();
                          _onQueryChanged('', immediate: true);
                        },
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: TwitchDiscoveryColors.pillBg,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: TwitchDiscoveryColors.pillBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: TwitchDiscoveryColors.pillBorder,
                  ),
                ),
              ),
            ),
          ),
        if (_tab == _StickerTab.search &&
            _query.trim().isEmpty &&
            _recent.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        const Text(
                          '最近搜索',
                          style: TextStyle(
                            color: OriginColors.muted,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 6),
                        for (final item in _recent)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              label: Text(
                                item,
                                style: const TextStyle(fontSize: 11),
                              ),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                _searchController.text = item;
                                _onQueryChanged(item, immediate: true);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '清空最近搜索',
                  visualDensity: VisualDensity.compact,
                  onPressed: _clearRecent,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: OriginColors.muted,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: _loading
              ? const Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 8),
                      Text(
                        '正在加载',
                        style: TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                )
              : _error.isNotEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error,
                        style: const TextStyle(
                          color: OriginColors.danger,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => _loadPage(refresh: true),
                        child: const Text('重试'),
                      ),
                    ],
                  ),
                )
              : _items.isEmpty
              ? Center(
                  child: Text(
                    _tab == _StickerTab.library
                        ? '还没有收藏表情'
                        : '没有找到匹配的表情',
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12.5,
                    ),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  itemCount: _items.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1,
                  ),
                  itemBuilder: (context, index) =>
                      _buildStickerTile(_items[index]),
                ),
        ),
        if (!_loading && _error.isEmpty && _total > MemeStickerRepository.pageSize)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: _pageNo <= 1
                      ? null
                      : () {
                          setState(() => _pageNo--);
                          _loadPage();
                        },
                  child: const Text('上一页'),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    '$_pageNo / $totalPages',
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 12,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _pageNo * MemeStickerRepository.pageSize >= _total
                      ? null
                      : () {
                          setState(() => _pageNo++);
                          _loadPage();
                        },
                  child: const Text('下一页'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStickerTile(MemeSticker sticker) {
    final mediaUrl = trustedMemeStickerMediaUrl(sticker);
    final sending = _sendingId == sticker.id;
    final busyFav = _busyFavoriteId == sticker.id;
    return Stack(
      children: [
        Positioned.fill(
          child: Material(
            color: TwitchDiscoveryColors.pillBg,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              key: Key('sticker-tile-${sticker.id}'),
              borderRadius: BorderRadius.circular(10),
              onTap: widget.disabled || _sendingId != null
                  ? null
                  : () => _selectSticker(sticker),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: TwitchDiscoveryColors.pillBorder),
                ),
                child: sending
                    ? const Center(
                        child: SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : mediaUrl != null
                    ? Image.network(
                        mediaUrl,
                        fit: BoxFit.contain,
                        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                        errorBuilder: (_, _, _) => Center(
                          child: Text(
                            sticker.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: OriginColors.secondary,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      )
                    : Center(
                        child: Text(
                          sticker.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: Material(
            color: Colors.black.withValues(alpha: .55),
            shape: const CircleBorder(),
            child: InkWell(
              key: Key('sticker-favorite-${sticker.id}'),
              customBorder: const CircleBorder(),
              onTap: _busyFavoriteId != null
                  ? null
                  : () => _toggleFavorite(sticker),
              child: SizedBox(
                width: 24,
                height: 24,
                child: Center(
                  child: busyFav
                      ? const SizedBox.square(
                          dimension: 12,
                          child: CircularProgressIndicator(strokeWidth: 1.6),
                        )
                      : Icon(
                          sticker.favorited
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 13,
                          color: sticker.favorited
                              ? OriginColors.hot
                              : Colors.white70,
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
