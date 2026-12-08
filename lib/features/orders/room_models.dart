import 'dart:convert';

class OrderRoomMember {
  const OrderRoomMember({
    required this.userId,
    required this.name,
    required this.role,
    this.avatarUrl = '',
    this.inRoom = true,
    this.voiceOnline = false,
    this.microphoneEnabled = false,
    this.userType = 2,
    this.rtcUserId = '',
    this.rtcAccessEnabled = true,
    this.auditionQueueState = '',
  });

  final String userId;
  final String name;
  final String role;
  final String avatarUrl;
  final bool inRoom;
  final bool voiceOnline;
  final bool microphoneEnabled;
  final int userType;
  final String rtcUserId;
  final bool rtcAccessEnabled;
  final String auditionQueueState;

  bool get auditionVoiceReady => inRoom && voiceOnline && rtcAccessEnabled;

  OrderRoomMember copyWith({
    bool? inRoom,
    bool? voiceOnline,
    bool? microphoneEnabled,
  }) {
    return OrderRoomMember(
      userId: userId,
      name: name,
      role: role,
      avatarUrl: avatarUrl,
      inRoom: inRoom ?? this.inRoom,
      voiceOnline: voiceOnline ?? this.voiceOnline,
      microphoneEnabled: microphoneEnabled ?? this.microphoneEnabled,
      userType: userType,
      rtcUserId: rtcUserId,
      rtcAccessEnabled: rtcAccessEnabled,
      auditionQueueState: auditionQueueState,
    );
  }
}

class OrderRoomSnapshot {
  const OrderRoomSnapshot({
    required this.id,
    required this.name,
    this.chatRoomId = '',
    this.orderId = '',
    this.members = const [],
    this.availableActions = const [],
    this.orderActions = const [],
    this.canReadMessages,
    this.version = 0,
    this.status = '',
    this.roomPurpose = '',
    this.contextLabel = '',
    this.joined = true,
    this.permissions = const [],
    this.auditionQueueVersion = 0,
    this.auditionQueuePaused = false,
  });

  final String id;
  final String name;
  final String chatRoomId;
  final String orderId;
  final List<OrderRoomMember> members;
  final List<String> availableActions;
  final List<String> orderActions;
  final bool? canReadMessages;
  final int version;
  final String status;
  final String roomPurpose;
  final String contextLabel;
  final bool joined;
  final List<String> permissions;
  final int auditionQueueVersion;
  final bool auditionQueuePaused;

  bool get canControlAuditionMic =>
      roomPurpose == 'AUDITION' &&
      joined &&
      !isClosed &&
      version > 0 &&
      availableActions.contains(
        auditionQueueVersion > 0
            ? 'CONTROL_AUDITION_QUEUE'
            : 'CONTROL_AUDITION_MICROPHONE',
      );

  bool isOnAuditionMic(OrderRoomMember member) => auditionQueueVersion > 0
      ? member.auditionQueueState == 'CURRENT'
      : member.microphoneEnabled;

  bool canChangeAuditionMic(OrderRoomMember member) {
    if (!canControlAuditionMic ||
        !member.inRoom ||
        member.userType != 2 ||
        member.role != '陪玩') {
      return false;
    }
    if (auditionQueueVersion == 0) return member.auditionVoiceReady;
    if (isOnAuditionMic(member)) return true;
    return !auditionQueuePaused &&
        member.auditionVoiceReady &&
        (member.auditionQueueState == 'WAITING' ||
            member.auditionQueueState == 'DONE');
  }

  bool get isSupportRoom =>
      roomPurpose.toUpperCase() == 'CUSTOMER_SERVICE' ||
      contextLabel.startsWith('cs-profile:');

  bool get isOneOnOneChatRoom =>
      roomPurpose.toUpperCase() == 'PLAYMATE_PRIVATE' ||
      contextLabel.startsWith('pm-private:');

  bool get isClosed {
    final normalized = status.toUpperCase();
    return normalized == 'CLOSED' || normalized == 'ENDED';
  }

  String? get supportProfileAgentId {
    if (!contextLabel.startsWith('cs-profile:')) return null;
    final parts = contextLabel.split(':');
    if (parts.length < 2 || parts[1].isEmpty) return null;
    return parts[1];
  }

  OrderRoomSnapshot copyWith({
    List<OrderRoomMember>? members,
    String? chatRoomId,
    bool? joined,
    String? status,
  }) {
    return OrderRoomSnapshot(
      id: id,
      name: name,
      chatRoomId: chatRoomId ?? this.chatRoomId,
      orderId: orderId,
      members: members ?? this.members,
      availableActions: availableActions,
      orderActions: orderActions,
      canReadMessages: canReadMessages,
      version: version,
      status: status ?? this.status,
      roomPurpose: roomPurpose,
      contextLabel: contextLabel,
      joined: joined ?? this.joined,
      permissions: permissions,
      auditionQueueVersion: auditionQueueVersion,
      auditionQueuePaused: auditionQueuePaused,
    );
  }
}

class RoomChatMessage {
  const RoomChatMessage({
    required this.id,
    required this.content,
    required this.senderName,
    required this.mine,
    this.system = false,
    this.messageType = 1,
    this.sendTime = '',
    this.clientMessageId = '',
    this.messageSeq = '',
    this.roomId = '',
  });

  final String id;
  final String content;
  final String senderName;
  final bool mine;
  final bool system;
  final int messageType;
  ({String id, String name, String skuId})? get serviceRecommendation {
    if (messageType != 2) return null;
    try {
      final data = jsonDecode(content);
      if (data is! Map ||
          (data['type'] != null && data['type'] != 'service_recommend')) {
        return null;
      }
      final id = data['productId']?.toString().trim() ?? '';
      final name = data['displayName']?.toString().trim() ?? '';
      if (id.isEmpty || name.isEmpty) return null;
      return (id: id, name: name, skuId: data['skuId']?.toString() ?? '');
    } on FormatException {
      return null;
    }
  }

  String get displayContent => switch (messageType) {
    1 || 7 => content,
    2 => '服务推荐卡',
    10 => '客服下单卡',
    11 => '咨询卡',
    3 => '语音介绍',
    4 => '图片',
    5 => '文件',
    6 => '视频',
    8 => '评价邀请',
    9 => '礼物',
    _ => '暂不支持的消息类型',
  };
  final String sendTime;
  final String clientMessageId;
  final String messageSeq;
  final String roomId;
}
