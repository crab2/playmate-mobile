import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/json_codec.dart';
import '../ranking/live_leaderboard_models.dart';

enum LibraryTab { following, favorites, reviews, invites, refunds }

class PlayerLibrary {
  PlayerLibrary(this.api, this.tenant);
  final ApiClient api;
  final String tenant;

  Future<LiveLeaderboardSummary> leaderboardHomePreview() async {
    final dto = asJsonMap(
      await api.get<dynamic>(
        '/client/leaderboard/home-preview',
        query: {'tenantCode': tenant},
      ),
    );
    return LiveLeaderboardSummary.fromJson(dto);
  }

  Future<LiveLeaderboardSummary> leaderboardStrategy() async {
    final dto = asJsonMap(
      await api.get<dynamic>(
        '/client/leaderboard/summary',
        query: {'tenantCode': tenant, 'includeRows': false},
      ),
    );
    return LiveLeaderboardSummary.fromJson(dto);
  }

  Future<Map<String, LiveLeaderboardBoard>> leaderboardPeriod(
    String strategyId,
    String periodType,
  ) async {
    final dto = asJsonMap(
      await api.get<dynamic>(
        '/client/leaderboard/period',
        query: {
          'tenantCode': tenant,
          'strategyId': strategyId,
          'periodType': periodType,
        },
      ),
    );
    final result = <String, LiveLeaderboardBoard>{};
    for (final entry in dto.entries) {
      if (entry.value is! Map) continue;
      final board = LiveLeaderboardBoard.fromPageJson(asJsonMap(entry.value));
      final key = board.trackCode.isNotEmpty ? board.trackCode : entry.key;
      if (key.isNotEmpty &&
          (board.periodType.isEmpty || board.periodType == periodType)) {
        result[key] = board;
      }
    }
    return result;
  }

  Future<List<Map<String, dynamic>>> rankings() async {
    final dto = asJsonMap(
      await api.get<dynamic>(
        '/client/leaderboard/home-preview',
        query: {'tenantCode': tenant},
      ),
    );
    if (dto['configured'] != true) return [];
    return (dto['leaderboards'] as List)
        .whereType<Map>()
        .map(asJsonMap)
        .where(
          (board) =>
              board['rows'] is List && (board['rows'] as List).isNotEmpty,
        )
        .toList();
  }

  Future<({List<Map<String, dynamic>> rows, int total})> page(
    LibraryTab tab,
    int page, {
    String profile = '',
    int rating = 0,
  }) async {
    if (tab == LibraryTab.invites) {
      final dto = await api.get<dynamic>('/client/room/invite/pending');
      if (dto is! List) throw const FormatException('邀请列表不完整');
      final rows = dto.whereType<Map>().map(asJsonMap).toList();
      return (rows: rows, total: rows.length);
    }
    final dto = asJsonMap(
      await api.get<dynamic>(
        switch (tab) {
          LibraryTab.following => '/client/playmate/page',
          LibraryTab.favorites => '/client/catalog/service/page',
          LibraryTab.refunds => '/client/payment/recharge/revocation/page',
          _ => '/client/reputation/page',
        },
        query: {
          'pageNo': page,
          'pageSize': 20,
          if (tab == LibraryTab.following || tab == LibraryTab.favorites)
            'tenantCode': tenant,
          if (tab == LibraryTab.following) 'followingOnly': true,
          if (tab == LibraryTab.favorites) 'favoriteOnly': true,
          if (tab == LibraryTab.reviews) 'playmateProfileId': profile,
          if (rating > 0) 'rating': rating,
        },
      ),
    );
    final raw = dto['list'];
    final total = asInt(dto['total'], -1);
    if (raw is! List || total < 0) throw const FormatException('列表数据不完整');
    return (rows: raw.whereType<Map>().map(asJsonMap).toList(), total: total);
  }

  Future<List<String>> invalid(bool follow) async {
    final raw = asJsonMap(await api.get<dynamic>('/client/relation/invalid'));
    return asStringList(raw[follow ? 'playmateProfileIds' : 'productIds']);
  }

  Future<void> change(bool follow, String id, bool enabled) async {
    final ack = await api.post<dynamic>(
      follow ? '/client/relation/follow' : '/client/relation/favorite',
      body: {
        (follow ? 'playmateProfileId' : 'productId'): id,
        'enabled': enabled,
      },
    );
    if (ack != true) {
      throw const ApiError('未收到变更确认，请刷新', kind: ApiErrorKind.protocol);
    }
  }

  Future<Map<String, dynamic>> guestRoom(String id) async {
    final r = asJsonMap(
      await api.get<dynamic>(
        '/client/room/get',
        query: {'id': id, 'historyAccessVersion': 1},
      ),
    );
    if (asId(r['id']) != id ||
        !(asStringList(r['availableActions']).contains('INVITE_ORDER_GUEST'))) {
      throw const ApiError('当前无权管理房间邀请', kind: ApiErrorKind.forbidden);
    }
    return r;
  }

  Future<List<Map<String, dynamic>>> sent(String room) async {
    final raw = await api.get<dynamic>(
      '/client/room/order-guest/sent',
      query: {'roomId': room},
    );
    if (raw is! List) throw const FormatException('邀请数据不完整');
    return raw.whereType<Map>().map(asJsonMap).toList();
  }

  Future<Map<String, dynamic>> friends(int page) async => asJsonMap(
    await api.get<dynamic>(
      '/client/social/friend/list',
      query: {'pageNo': page, 'pageSize': 20},
    ),
  );
  Future<void> writeGuest(
    String room,
    String id,
    bool cancel,
    String no,
  ) async {
    await api.post<dynamic>(
      cancel
          ? '/client/room/order-guest/cancel'
          : '/client/room/order-guest/invite',
      body: {
        if (cancel) 'inviteId': id,
        if (!cancel) ...{
          'roomId': room,
          'inviteeUserIds': [id],
        },
        'requestNo': no,
      },
    );
  }

  Future<Map<String, String>> reviewTags() async {
    final raw = await api.get<dynamic>('/client/reputation/tags');
    if (raw is! List) throw const FormatException('标签不可用');
    return {
      for (final tag in raw.whereType<Map>())
        if (tag['enabled'] == true &&
            asId(tag['id']).isNotEmpty &&
            asString(tag['name']).isNotEmpty)
          asId(tag['id']): asString(tag['name']),
    };
  }

  Future<String> respond(String invite, String action, String requestNo) async {
    final dto = asJsonMap(
      await api.post<dynamic>(
        '/client/room/order-guest/respond',
        body: {'inviteId': invite, 'action': action, 'requestNo': requestNo},
      ),
    );
    return asId(dto['roomId']);
  }
}
