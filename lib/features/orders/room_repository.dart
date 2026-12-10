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

  static const int conversationPageSize = 30;
  static const int messagePageSize = 30;
  static const int messageSearchPageSize = 20;

  final ApiClient _api;

  Future<PageResult<OrderRoomSnapshot>> page({
    int pageNo = 1,
    int pageSize = conversationPageSize,
    String? roomCategory,
    String? roomType,
    String? roomPurpose,
    String? keyword,
    bool joinedOnly = true,
  }) async {
    final trimmedKeyword = keyword?.trim() ?? '';
    final dto = await _api.get<dynamic>(
      '/client/room/page',
      query: {
        'historyAccessVersion': 1,
        'joinedOnly': joinedOnly,
        'pageNo': pageNo,
        'pageSize': pageSize,
        if (roomCategory != null && roomCategory.isNotEmpty)
          'roomCategory': roomCategory,
        if (roomType != null && roomType.isNotEmpty) 'roomType': roomType,
        if (roomPurpose != null && roomPurpose.isNotEmpty)
          'roomPurpose': roomPurpose,
        if (trimmedKeyword.isNotEmpty) 'keyword': trimmedKeyword,
      },
    );
    final json = asJsonMap(dto);
    final rows = json['list'];
    final total = asInt(json['total'], -1);
    if (rows is! List || total < 0) {
      throw const ApiError('会话列表返回的数据不完整，请重试', kind: ApiErrorKind.protocol);
    }
    final rooms = rows
        .whereType<Map>()
        .map((row) => mapOrderRoomSnapshot(asJsonMap(row)))
        .where((room) => room.id.isNotEmpty && !room.isRetiredAfterSale)
        .toList();
    return PageResult(list: rooms, total: total);
  }

  Future<RoomUnreadSummary> unreadSummary() async {
    final dto = asJsonMap(await _api.get<dynamic>('/client/room/unread-summary'));
    final rawMap = asJsonMap(dto['unreadByRoomId']);
    final unreadByRoomId = <String, int>{};
    for (final entry in rawMap.entries) {
      final roomId = entry.key.trim();
      final count = asInt(entry.value, 0);
      if (roomId.isNotEmpty && count > 0) {
        unreadByRoomId[roomId] = count;
      }
    }
    final sumFromMap = unreadByRoomId.values.fold<int>(0, (a, b) => a + b);
    final parsedMessages = asInt(dto['unreadMessages'], -1);
    final parsedRooms = asInt(dto['unreadRooms'], -1);
    if (parsedMessages < 0 && rawMap.isEmpty && !dto.containsKey('unreadMessages')) {
      throw const ApiError('会话未读摘要不完整，请重试', kind: ApiErrorKind.protocol);
    }
    final unreadMessages = parsedMessages >= 0 ? parsedMessages : sumFromMap;
    final unreadRooms = parsedRooms > unreadByRoomId.length
        ? parsedRooms
        : unreadByRoomId.length;
    return RoomUnreadSummary(
      unreadMessages: unreadMessages,
      unreadRooms: unreadRooms,
      unreadByRoomId: unreadByRoomId,
    );
  }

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
      query: {'id': roomId, 'historyAccessVersion': 1},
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

  Future<RoomMessagesPageResult> messagesPage(
    String chatRoomId, {
    int pageNo = 1,
    int pageSize = messagePageSize,
    String? beforeMessageSeq,
  }) async {
    final dto = await _api.get<dynamic>(
      '/client/customer-service/messages/messages/page',
      query: {
        'roomId': chatRoomId,
        'pageNo': pageNo,
        'pageSize': pageSize,
        if (beforeMessageSeq != null && beforeMessageSeq.isNotEmpty)
          'beforeMessageSeq': beforeMessageSeq,
      },
    );
    final json = asJsonMap(dto);
    final rawList = json['list'];
    if (rawList is! List) {
      return const RoomMessagesPageResult(
        messages: [],
        total: 0,
        hasMore: false,
      );
    }
    final mapped = rawList
        .whereType<Map>()
        .map((item) => mapRoomChatMessage(asJsonMap(item)))
        .toList();
    final ordered = _normalizeChronologicalMessages(mapped);
    String oldestSeq = '';
    for (final message in ordered) {
      if (isPositiveBigIntSeq(message.messageSeq)) {
        if (oldestSeq.isEmpty ||
            compareBigIntSeq(message.messageSeq, oldestSeq) < 0) {
          oldestSeq = message.messageSeq;
        }
      }
    }
    final total = asInt(json['total'], mapped.length);
    final hasMore =
        mapped.length >= pageSize && total > mapped.length && oldestSeq.isNotEmpty;
    return RoomMessagesPageResult(
      messages: ordered,
      total: total,
      hasMore: hasMore,
      oldestSeq: oldestSeq,
    );
  }

  Future<List<RoomChatMessage>> messages(String chatRoomId) async {
    final page = await messagesPage(chatRoomId, pageNo: 1, pageSize: 50);
    return page.messages;
  }

  Future<PageResult<RoomChatMessage>> searchMessages({
    required String chatRoomId,
    int pageNo = 1,
    int pageSize = messageSearchPageSize,
    String? keyword,
    List<int>? messageTypes,
    String? beforeMessageSeq,
  }) async {
    final trimmed = keyword?.trim() ?? '';
    final hasFilter =
        trimmed.isNotEmpty || (messageTypes != null && messageTypes.isNotEmpty);
    try {
      final dto = await _api.get<dynamic>(
        '/client/customer-service/messages/messages/search',
        query: {
          'roomId': chatRoomId,
          'pageNo': pageNo,
          'pageSize': pageSize,
          if (trimmed.isNotEmpty) 'keyword': trimmed,
          if (messageTypes != null && messageTypes.isNotEmpty)
            'messageTypes': messageTypes.join(','),
          if (beforeMessageSeq != null && beforeMessageSeq.isNotEmpty)
            'beforeMessageSeq': beforeMessageSeq,
        },
      );
      final json = asJsonMap(dto);
      final rawList = json['list'];
      if (rawList is! List) {
        return const PageResult(list: [], total: 0);
      }
      final list = rawList
          .whereType<Map>()
          .map((item) => mapRoomChatMessage(asJsonMap(item)))
          .toList();
      final sortedDesc = _sortMessagesDesc(list);
      return PageResult(
        list: sortedDesc,
        total: asInt(json['total'], sortedDesc.length),
      );
    } on ApiError catch (error) {
      if ((error.status == 404 || error.status == 405) && !hasFilter) {
        final fallback = await messagesPage(
          chatRoomId,
          pageNo: pageNo,
          pageSize: pageSize,
          beforeMessageSeq: beforeMessageSeq,
        );
        return PageResult(
          list: fallback.messages.reversed.toList(),
          total: fallback.total,
        );
      }
      rethrow;
    }
  }

  Future<RoomReadReceipt?> markMessagesRead({
    required String chatRoomId,
    required String lastReadMessageSeq,
  }) async {
    if (chatRoomId.isEmpty || !isPositiveBigIntSeq(lastReadMessageSeq)) {
      return null;
    }
    final dto = await _api.post<dynamic>(
      '/client/customer-service/messages/messages/read',
      body: {
        'roomId': chatRoomId,
        'lastReadMessageSeq': lastReadMessageSeq,
      },
    );
    if (dto == null) return null;
    final json = asJsonMap(dto);
    final returnedRoomId = asId(json['roomId'], chatRoomId);
    if (returnedRoomId != chatRoomId) return null;
    return RoomReadReceipt(
      roomId: returnedRoomId,
      unreadCount: asInt(json['unreadCount'], 0).clamp(0, 1 << 30),
      lastReadMessageId: asId(json['lastReadMessageId']),
      lastReadMessageSeq: asId(json['lastReadMessageSeq'], lastReadMessageSeq),
    );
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

List<RoomChatMessage> _normalizeChronologicalMessages(
  List<RoomChatMessage> list,
) {
  if (list.length <= 1) return list;
  final seqCount = list.where((m) => isNonNegativeBigIntSeq(m.messageSeq)).length;
  if (seqCount == list.length) {
    final sorted = [...list];
    sorted.sort((a, b) => compareBigIntSeq(a.messageSeq, b.messageSeq));
    return sorted;
  }
  // 兼容旧测试与无 messageSeq 降序返回。
  return list.reversed.toList();
}

List<RoomChatMessage> _sortMessagesDesc(List<RoomChatMessage> list) {
  if (list.length <= 1) return list;
  final seqCount = list.where((m) => isNonNegativeBigIntSeq(m.messageSeq)).length;
  if (seqCount == list.length) {
    final sorted = [...list];
    sorted.sort((a, b) => compareBigIntSeq(b.messageSeq, a.messageSeq));
    return sorted;
  }
  return list.reversed.toList();
}

List<MessageVisibleRange> _mapVisibleRanges(dynamic raw) {
  if (raw is! List) return const [];
  final ranges = <MessageVisibleRange>[];
  for (final item in raw.whereType<Map>()) {
    final map = asJsonMap(item);
    final afterSeq = asId(map['afterSeq']);
    if (!isNonNegativeBigIntSeq(afterSeq)) continue;
    final rawThrough = map['throughSeq'];
    final throughSeq = rawThrough == null ? null : asId(rawThrough);
    if (throughSeq != null &&
        throughSeq.isNotEmpty &&
        !isNonNegativeBigIntSeq(throughSeq)) {
      continue;
    }
    ranges.add(
      MessageVisibleRange(
        afterSeq: afterSeq,
        throughSeq: (throughSeq == null || throughSeq.isEmpty) ? null : throughSeq,
      ),
    );
  }
  return ranges;
}

OrderRoomSnapshot mapOrderRoomSnapshot(Map<String, dynamic> dto) {
  final members = dto['members'];
  final permissions = dto['permissions'] is List
      ? asStringList(
          dto['permissions'],
        ).map((item) => item.toUpperCase()).toList()
      : const <String>[];
  final roomAccessMode = asInt(dto['roomAccessMode'], 1);
  final historyMaxMessageSeq = asId(dto['historyMaxMessageSeq']);
  final messageVisibilityVersion = asInt(dto['messageVisibilityVersion'], 0);
  final messageVisibleRanges = _mapVisibleRanges(dto['messageVisibleRanges']);
  final rawName = asString(dto['name'], asString(dto['contextLabel'], '沟通房间'));
  final parsedMemberCount = dto['memberCount'] == null
      ? null
      : asInt(dto['memberCount'], 0);
  final mapped = OrderRoomSnapshot(
    id: asId(dto['id'], asId(dto['roomId'])),
    name: rawName,
    chatRoomId: asId(dto['chatRoomId']),
    canReadMessages: dto['permissions'] is List
        ? permissions.contains('READ_MESSAGE')
        : null,
    orderId: asId(dto['orderId']),
    orderNo: asString(dto['orderNo']),
    version: asInt(dto['version']),
    status: asString(dto['status']),
    roomPhase: asString(dto['roomPhase']).toUpperCase(),
    roomType: asString(dto['roomType']).toUpperCase(),
    roomPurpose: asString(dto['roomPurpose']).toUpperCase(),
    displayType: asString(dto['displayType']).toUpperCase(),
    roomCategory: asString(dto['roomCategory']).toUpperCase(),
    roomCategoryLabel: asString(dto['roomCategoryLabel']),
    contextLabel: asString(dto['contextLabel']),
    joined: asBool(dto['joined'], true),
    permissions: permissions,
    memberCount: parsedMemberCount,
    onlineCount: asInt(dto['onlineCount'], 0),
    unreadCount: asInt(dto['unreadCount'], 0).clamp(0, 1 << 30),
    lastCommunicationTime: asString(dto['lastCommunicationTime']),
    lastMessagePreview: dto['lastMessagePreview']?.toString() ?? '',
    roomAccessMode: roomAccessMode,
    historyMaxMessageSeq: historyMaxMessageSeq,
    messageVisibilityVersion: messageVisibilityVersion,
    messageVisibleRanges: messageVisibleRanges,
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
  if (roomAccessMode == 2) {
    final historyName =
        rawName.endsWith(' - 历史会话') ? rawName : '历史会话';
    return OrderRoomSnapshot(
      id: mapped.id,
      name: historyName,
      chatRoomId: mapped.chatRoomId,
      version: mapped.version,
      status: mapped.status,
      roomPhase: mapped.roomPhase,
      roomType: mapped.roomType,
      roomPurpose: mapped.roomPurpose,
      displayType: mapped.displayType,
      roomCategory: 'ORDER_FULFILLMENT',
      roomCategoryLabel: '订单履约',
      joined: false,
      permissions: const ['VIEW', 'READ_MESSAGE'],
      availableActions: const ['VIEW_HISTORY'],
      canReadMessages: true,
      memberCount: 0,
      onlineCount: 0,
      unreadCount: 0,
      lastCommunicationTime: mapped.lastCommunicationTime,
      lastMessagePreview: mapped.lastMessagePreview,
      roomAccessMode: 2,
      historyMaxMessageSeq: historyMaxMessageSeq,
      messageVisibilityVersion: messageVisibilityVersion,
      messageVisibleRanges: messageVisibleRanges,
    );
  }
  return mapped;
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
    senderUserType: asInt(dto['senderParticipantType'], 0),
    senderAvatarUrl: asString(dto['senderAvatar']),
    system: asInt(dto['messageType']) == 7,
    messageType: asInt(dto['messageType'], 1),
    sendTime: asString(dto['sendTime']),
    clientMessageId: asString(dto['clientMessageId']),
    messageSeq: asId(dto['messageSeq']),
    roomId: asId(dto['roomId'], asId(dto['chatRoomId'])),
  );
}
