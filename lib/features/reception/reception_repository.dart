import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/http_transport.dart';
import '../../core/api/json_codec.dart';
import 'reception_state.dart';

class SupportAgent {
  const SupportAgent(
    this.id,
    this.name,
    this.description,
    this.status,
    this.canContact,
  );
  final String id, name, description, status;
  final bool canContact;
}

class ReceptionRepository {
  ReceptionRepository(this.api, this.tenantCode);
  final ApiClient api;
  final String tenantCode;

  Future<PageResult<SupportAgent>> agents(int page) async {
    final data = asJsonMap(
      await api.get<dynamic>(
        '/client/cs-profile/page',
        query: {
          'tenantCode': tenantCode,
          'pageNo': page,
          'pageSize': 20,
          'status': 'ALL',
          'sort': 'RECOMMENDED',
          'includeStats': false,
        },
      ),
    );
    final list = data['list'];
    if (list is! List) {
      throw const ApiError('客服列表格式异常', kind: ApiErrorKind.protocol);
    }
    return PageResult(
      list: [
        for (final item in list.whereType<Map>())
          if (asId(item['id']).isNotEmpty)
            SupportAgent(
              asId(item['id']),
              asString(item['displayName'], '客服'),
              asString(item['intro'], asString(item['duty'])),
              asString(item['statusText'], switch (item['status']) {
                'ONLINE' => '在线',
                'BUSY' => '忙碌',
                'OFFLINE' => '离线',
                _ => '状态未知',
              }),
              asStringList(item['availableActions']).contains('CALL'),
            ),
      ],
      total: asInt(data['total'], list.length),
    );
  }

  Future<ActiveReception?> current() async {
    final raw = await api.get<dynamic>(
      '/client/customer/reception/current',
      options: receptionRequestOptions,
    );
    return raw == null ? null : ActiveReception.fromJson(raw);
  }

  Future<String> start(String agentId, String requestNo) =>
      _start({'scene': 2, 'agentId': agentId, 'requestNo': requestNo});

  Future<String> consultService({
    required Map<String, dynamic> context,
    required String requestNo,
  }) => _start({...context, 'requestNo': requestNo, 'preferShortQueue': true});

  Future<String> _start(Map<String, dynamic> body) async => _roomId(
    asJsonMap(
      await api.post<dynamic>(
        '/client/reception/support/consultation/start',
        options: receptionRequestOptions,
        body: body,
      ),
    ),
  );

  Future<ReceptionRound> roomState(String roomId) async =>
      ReceptionRound.fromJson(
        await api.get<dynamic>(
          '/client/customer/reception-state',
          options: receptionRequestOptions,
          query: {'roomId': roomId},
        ),
        roomId,
      );

  Future<void> cancelWaiting(String roomId, WaitingRound request) async {
    if (request.version == null) {
      // Older queued work sessions have a session ID, not a reception request ID.
      await api.post<dynamic>(
        '/client/customer/work-sessions/cancel',
        options: receptionRequestOptions,
        body: {'roomId': roomId, 'expectedSessionId': request.id},
      );
      return;
    }
    final data = asJsonMap(
      await api.post<dynamic>(
        '/client/customer/reception-requests/cancel',
        options: receptionRequestOptions,
        body: {'requestId': request.id, 'expectedVersion': request.version},
      ),
    );
    final result = asJsonMap(data['receptionRequest']);
    if (data['receptionRequestVersion'] != receptionProtocolVersion ||
        asId(result['roomId']) != roomId ||
        asId(result['id']) != request.id ||
        result['status'] != 3) {
      throw const ApiError('取消结果暂未确认，请刷新接待状态', kind: ApiErrorKind.protocol);
    }
  }

  Future<String> switchWaiting(
    String sourceRoomId,
    ReceptionRequest request,
    String targetAgentId,
  ) async {
    // One immutable command per confirmed source revision and target, including after a lost reply.
    final data = asJsonMap(
      await api.post<dynamic>(
        '/client/customer/reception-requests/switch',
        options: receptionRequestOptions,
        body: {
          'requestNo': 'switch-${request.id}-${request.version}-$targetAgentId',
          'requestId': request.id,
          'expectedVersion': request.version,
          'targetAgentId': targetAgentId,
        },
      ),
    );
    final roomId = _roomId(data);
    final result = asJsonMap(data['request']);
    if (asId(data['sourceRoomId']) != sourceRoomId ||
        roomId == sourceRoomId ||
        asId(result['roomId']) != roomId ||
        asId(result['id']).isEmpty ||
        asId(result['id']) == request.id) {
      throw const ApiError('切换结果暂未确认，请刷新当前咨询', kind: ApiErrorKind.protocol);
    }
    return roomId;
  }

  String _roomId(Map<String, dynamic> data) {
    final id = asId(data['roomId']);
    if (id.isEmpty) {
      throw const ApiError('客服接待房间暂不可用，请刷新', kind: ApiErrorKind.protocol);
    }
    return id;
  }
}
