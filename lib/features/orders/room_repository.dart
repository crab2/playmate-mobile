import 'package:uuid/uuid.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/http_transport.dart';
import '../../core/api/json_codec.dart';
import '../voice/trtc_models.dart';
import 'room_models.dart';
import 'order_mappers.dart';
import 'voice_call_state.dart';

class RoomRepository {
  RoomRepository(this._api);

  final ApiClient _api;

  Future<OrderRoomSnapshot> setAuditionOnMic(
    OrderRoomSnapshot room,
    String userId,
    bool onMic, {
    required String requestNo,
  }) async {
    final queueVersion = room.auditionQueueVersion;
    final dto = await _api.post<dynamic>(
      queueVersion > 0
          ? '/client/room/audition/queue'
          : '/client/room/member/microphone',
      body: {
        'roomId': room.id,
        'targetUserId': userId,
        'expectedRoomVersion': room.version,
        'requestNo': requestNo,
        if (queueVersion > 0)
          'action': !onMic ? 'FINISH' : (queueVersion >= 2 ? 'ADD' : 'START')
        else ...{
          'targetUserType': 2,
          'enabled': onMic,
        },
      },
    );
    final updated = mapOrderRoomSnapshot(asJsonMap(dto));
    if (updated.id != room.id || updated.version < room.version) {
      throw const ApiError('暂未确认麦位操作结果，请刷新名单', kind: ApiErrorKind.protocol);
    }
    return updated;
  }

  Future<String> openCompanionChat(String profileId, String requestNo) async {
    final dto = asJsonMap(
      await _api.post<dynamic>(
        '/client/consultation/voice/start',
        body: {'playmateProfileId': profileId, 'requestNo': requestNo},
      ),
    );
    final roomId = asId(dto['roomId']);
    final target = asId(dto['playmateProfileId']);
    if (roomId.isEmpty || (target.isNotEmpty && target != profileId)) {
      throw const ApiError('无法确认陪玩会话，请重新进入', kind: ApiErrorKind.protocol);
    }
    return roomId;
  }

  Future<OrderRoomSnapshot> get(String roomId) async {
    final dto = await _api.get<dynamic>(
      '/client/room/get',
      query: {'id': roomId},
    );
    return mapOrderRoomSnapshot(asJsonMap(dto));
  }

  Future<OrderRoomSnapshot> join(String roomId) async {
    final dto = await _api.post<dynamic>(
      '/client/room/join',
      body: {'roomId': roomId, 'requestNo': const Uuid().v4()},
    );
    return mapOrderRoomSnapshot(asJsonMap(dto));
  }

  Future<List<RoomChatMessage>> messages(String chatRoomId) async {
    final dto = await _api.get<dynamic>(
      '/client/customer-service/messages/messages/page',
      query: {'roomId': chatRoomId, 'pageNo': 1, 'pageSize': 50},
    );
    final json = asJsonMap(dto);
    final list = json['list'];
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((item) => mapRoomChatMessage(asJsonMap(item)))
        .toList()
        .reversed
        .toList();
  }

  Future<TrtcCredential> trtcCredential(String roomId) async {
    final dto = await _api.post<dynamic>(
      '/client/room/trtc-credential/get',
      body: {'roomId': roomId, 'requestNo': const Uuid().v4()},
    );
    return mapTrtcCredential(asJsonMap(dto));
  }

  Future<void> reportPresence(String roomId, String presenceStatus) async {
    await _api.post<dynamic>(
      '/client/room/presence/report',
      body: {
        'roomId': roomId,
        'presenceStatus': presenceStatus,
        'requestNo': const Uuid().v4(),
      },
    );
  }

  Future<RoomChatMessage> sendMessage({
    required String chatRoomId,
    required String content,
    String? clientMessageId,
  }) => sendTypedMessage(
    chatRoomId: chatRoomId,
    messageType: 1,
    content: content,
    clientMessageId: clientMessageId,
  );

  Future<RoomChatMessage> sendTypedMessage({
    required String chatRoomId,
    required int messageType,
    required String content,
    String? clientMessageId,
    bool preserveReadPosition = true,
  }) async {
    final dto = await _api.post<dynamic>(
      '/client/customer-service/messages/messages/send',
      options: receptionRequestOptions,
      body: {
        'roomId': chatRoomId,
        'receptionRequestVersion': receptionProtocolVersion,
        'clientMessageId': clientMessageId ?? const Uuid().v4(),
        'messageType': messageType,
        'content': content,
        if (preserveReadPosition) 'preserveReadPosition': true,
      },
    );
    return mapRoomChatMessage(asJsonMap(dto));
  }

  Future<VoiceCall> callMember({
    required String roomId,
    required String targetUserId,
    int targetUserType = 2,
    String? requestNo,
  }) async {
    final dto = await _api.post<dynamic>(
      '/client/room/member/call',
      body: {
        'roomId': roomId,
        'targetUserId': targetUserId,
        'targetUserType': targetUserType,
        'requestNo': requestNo ?? const Uuid().v4(),
      },
    );
    return mapVoiceCall(asJsonMap(dto));
  }

  Future<VoiceCall> callSupport({
    required String roomId,
    String? agentId,
    String? requestNo,
  }) async {
    final dto = await _api.post<dynamic>(
      '/client/reception/support/call',
      options: receptionRequestOptions,
      body: {
        'roomId': roomId,
        if (agentId != null && agentId.isNotEmpty) 'agentId': agentId,
        'requestNo': requestNo ?? const Uuid().v4(),
      },
    );
    return mapVoiceCall(asJsonMap(dto));
  }

  Future<List<VoiceCall>> pendingCalls({
    int pageNo = 1,
    int pageSize = 20,
  }) async {
    final dto = await _api.get<dynamic>(
      '/client/voice-call/pending-page',
      query: {'pageNo': pageNo, 'pageSize': pageSize},
    );
    final json = asJsonMap(dto);
    final list = json['list'];
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((item) => mapVoiceCall(asJsonMap(item)))
        .where((item) => item.id.isNotEmpty && item.roomId.isNotEmpty)
        .toList();
  }

  Future<VoiceCall> getCall(String callId) async {
    final dto = await _api.get<dynamic>(
      '/client/voice-call/get',
      query: {'id': callId},
    );
    return mapVoiceCall(asJsonMap(dto));
  }

  Future<VoiceCall> acceptCall(String callId, {String? requestNo}) async {
    final dto = await _api.post<dynamic>(
      '/client/voice-call/accept',
      body: {'callId': callId, 'requestNo': requestNo ?? const Uuid().v4()},
    );
    return mapVoiceCall(asJsonMap(dto));
  }

  Future<VoiceCall> rejectCall(String callId, {String? requestNo}) async {
    final dto = await _api.post<dynamic>(
      '/client/voice-call/reject',
      body: {'callId': callId, 'requestNo': requestNo ?? const Uuid().v4()},
    );
    return mapVoiceCall(asJsonMap(dto));
  }

  Future<VoiceCall> cancelCall(String callId, {String? requestNo}) async {
    final dto = await _api.post<dynamic>(
      '/client/voice-call/cancel',
      body: {'callId': callId, 'requestNo': requestNo ?? const Uuid().v4()},
    );
    return mapVoiceCall(asJsonMap(dto));
  }

  Future<VoiceCall> timeoutCall(String callId, {String? requestNo}) async {
    final dto = await _api.post<dynamic>(
      '/client/voice-call/timeout',
      body: {'callId': callId, 'requestNo': requestNo ?? const Uuid().v4()},
    );
    return mapVoiceCall(asJsonMap(dto));
  }
}

OrderRoomSnapshot mapOrderRoomSnapshot(Map<String, dynamic> dto) {
  final members = dto['members'];
  final permissions = dto['permissions'] is List
      ? asStringList(
          dto['permissions'],
        ).map((item) => item.toUpperCase()).toList()
      : const <String>[];
  return OrderRoomSnapshot(
    id: asId(dto['id'], asId(dto['roomId'])),
    name: asString(dto['name'], asString(dto['contextLabel'], '订单履约房')),
    chatRoomId: asId(dto['chatRoomId']),
    canReadMessages: dto['permissions'] is List
        ? permissions.contains('READ_MESSAGE')
        : null,
    orderId: asId(dto['orderId']),
    version: asInt(dto['version']),
    status: asString(dto['status']),
    roomPurpose: asString(dto['roomPurpose']).toUpperCase(),
    contextLabel: asString(dto['contextLabel']),
    joined: asBool(dto['joined'], true),
    permissions: permissions,
    auditionQueueVersion: asInt(dto['auditionQueueVersion']),
    auditionQueuePaused: asBool(dto['auditionQueuePaused']),
    orderActions: {
      ...mapAvailableActions(dto['orderActions']),
      ...mapAvailableActions(
        asJsonMap(dto['orderSummary'])['availableActions'],
      ),
    }.toList(),
    availableActions: dto['availableActions'] is List
        ? (dto['availableActions'] as List)
              .map((item) => asString(item).toUpperCase())
              .where((item) => item.isNotEmpty)
              .toList()
        : const [],
    members: members is List
        ? members
              .whereType<Map>()
              .map((item) => mapOrderRoomMember(asJsonMap(item)))
              .where((item) => item.userId.isNotEmpty || item.name.isNotEmpty)
              .toList()
        : const [],
  );
}

OrderRoomMember mapOrderRoomMember(Map<String, dynamic> dto) {
  final role = asString(
    dto['memberRole'],
    asString(dto['identityRole']),
  ).toUpperCase();
  final isSupport =
      role.contains('CS') || role.contains('MANAGER') || role.contains('ADMIN');
  return OrderRoomMember(
    userId: asId(dto['userId'], asId(dto['memberId'])),
    name: asString(dto['displayName'], '成员'),
    role: role.contains('PLAYMATE') || role.contains('AUDITION')
        ? '陪玩'
        : isSupport
        ? '客服'
        : '玩家',
    avatarUrl: asString(dto['avatarUrl']),
    inRoom:
        asString(dto['membershipStatus'], 'JOINED').toUpperCase() == 'JOINED',
    voiceOnline: asBool(dto['rtcConnected']),
    microphoneEnabled: asBool(dto['microphoneEnabled']),
    userType: asInt(dto['userType'], isSupport ? 1 : 2),
    rtcUserId: asString(dto['rtcUserId']),
    rtcAccessEnabled: asBool(dto['rtcAccessEnabled'], true),
    auditionQueueState: asString(dto['auditionQueueState']).toUpperCase(),
  );
}

TrtcCredential mapTrtcCredential(Map<String, dynamic> dto) {
  return TrtcCredential(
    sdkAppId: asInt(dto['sdkAppId']),
    rtcUserId: asString(dto['rtcUserId']),
    strRoomId: asString(dto['strRoomId']),
    userSig: asString(dto['userSig']),
    privateMapKey: asString(dto['privateMapKey']),
    scene: asString(dto['scene'], 'VOICE_CHAT_ROOM').toUpperCase(),
    role: asString(dto['role'], 'ANCHOR').toUpperCase(),
  );
}

RoomChatMessage mapRoomChatMessage(Map<String, dynamic> dto) {
  return RoomChatMessage(
    id: asId(dto['id'], asString(dto['clientMessageId'])),
    content: asString(dto['content']),
    senderName: asString(dto['senderName'], '房间成员'),
    mine: asBool(dto['mine']),
    system: asInt(dto['messageType']) == 7,
    messageType: asInt(dto['messageType'], 1),
    sendTime: asString(dto['sendTime']),
    clientMessageId: asString(dto['clientMessageId']),
    messageSeq: asId(dto['messageSeq']),
    roomId: asId(dto['roomId'], asId(dto['chatRoomId'])),
  );
}
