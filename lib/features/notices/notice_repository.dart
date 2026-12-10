import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/json_codec.dart';

enum NoticeCategory {
  order('ORDER'),
  money('MONEY'),
  system('SYSTEM');

  const NoticeCategory(this.code);
  final String code;

  static NoticeCategory? fromCode(String code) => switch (code) {
    'ORDER' => order,
    'MONEY' => money,
    'SYSTEM' => system,
    _ => null,
  };
}

class UserNotice {
  UserNotice.fromJson(Map<String, dynamic> json)
    : id = asId(json['id']),
      category = NoticeCategory.fromCode(asString(json['category'])),
      title = asString(json['title'], '通知'),
      content = asString(json['content']),
      createdTime = DateTime.tryParse(asString(json['createdTime']))?.toLocal(),
      read = asBool(json['read']),
      actionType = asString(json['actionType']).toUpperCase(),
      _actionValue = asId(json['actionValue']),
      _resourceId = asId(json['resourceId']),
      _hasBusinessAction = json['businessActionCode'] != null;

  final String id, title, content;
  final NoticeCategory? category;
  final DateTime? createdTime;
  final bool read, _hasBusinessAction;
  final String actionType, _actionValue, _resourceId;

  String? get playerOrderId {
    if (_hasBusinessAction ||
        (actionType != 'OPEN_PLAYER_ORDER' && actionType != 'OPEN_ORDER')) {
      return null;
    }
    if (_actionValue.isNotEmpty) return _actionValue;
    return _resourceId.isEmpty ? null : _resourceId;
  }

  String? get targetRoomId {
    if (actionType != 'OPEN_ROOM') return null;
    if (_actionValue.isNotEmpty) return _actionValue;
    return _resourceId.isEmpty ? null : _resourceId;
  }
}

class NoticeRepository {
  const NoticeRepository(this._api);

  static const pageSize = 20;
  static const _path = '/client/notice';
  static const _invalidResponse = ApiError(
    '通知服务返回的数据不完整，请重试',
    kind: ApiErrorKind.protocol,
  );

  final ApiClient _api;

  Future<PageResult<UserNotice>> page({
    required int pageNo,
    NoticeCategory? category,
  }) async {
    final json = asJsonMap(
      await _api.get<dynamic>(
        '$_path/page',
        query: {
          'pageNo': pageNo,
          'pageSize': pageSize,
          'category': ?category?.code,
        },
      ),
    );
    final rows = json['list'];
    final total = asInt(json['total'], -1);
    if (rows is! List || total < 0) throw _invalidResponse;
    final notices = rows
        .map((row) => UserNotice.fromJson(asJsonMap(row)))
        .toList();
    if (notices.any((notice) => notice.id.isEmpty)) throw _invalidResponse;
    return PageResult(list: notices, total: total);
  }

  Future<int> unreadCount() async {
    final json = asJsonMap(await _api.get<dynamic>('$_path/unread-count'));
    final count = asInt(json['total'], -1);
    if (count < 0) throw _invalidResponse;
    return count;
  }

  Future<void> markRead(String noticeId) =>
      _mark('$_path/read', {'noticeId': noticeId});

  Future<void> markAllRead() => _mark('$_path/read-all', {});

  Future<void> _mark(String path, Map<String, String> body) async {
    if (await _api.put<dynamic>(path, body: body) != true) {
      throw const ApiError('未能确认已读，请刷新后重试', kind: ApiErrorKind.protocol);
    }
  }
}
