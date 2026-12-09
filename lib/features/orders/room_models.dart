import 'dart:convert';
import 'dart:typed_data';

import '../chat/chat_attachment_models.dart';
import '../chat/chat_gift_policy.dart';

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
    this.localStatus = 'sent',
    this.uploadProgress,
    this.errorMessage,
    this.localImageBytes,
    this.localPreviewAttachment,
  });

  final String id;
  final String content;
  final String senderName;
  final bool mine;
  final bool system;
  final int messageType;
  final String sendTime;
  final String clientMessageId;
  final String messageSeq;
  final String roomId;
  final String localStatus;
  final int? uploadProgress;
  final String? errorMessage;
  final Uint8List? localImageBytes;
  final ChatAttachmentContent? localPreviewAttachment;

  bool get isSending => localStatus == 'sending';
  bool get isFailed => localStatus == 'failed';

  ChatAttachmentContent? get attachmentContent {
    if (messageType != 4 && messageType != 5 && messageType != 6) return null;
    return parseChatAttachmentContent(content) ?? localPreviewAttachment;
  }

  bool get isStickerMessage =>
      messageType == 4 && (attachmentContent?.isSticker == true);

  RoomGiftReceipt? get giftReceipt =>
      messageType == 9 ? parseRoomGiftReceipt(content) : null;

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
    4 => isStickerMessage ? '[表情]' : '[图片]',
    5 => attachmentContent != null
        ? '[文件] ${attachmentContent!.fileName}'
        : '[文件]',
    6 => '[视频]',
    8 => '评价邀请',
    9 => giftReceipt != null ? '[礼物] ${giftReceipt!.giftName}' : '[礼物]',
    _ => '暂不支持的消息类型',
  };

  RoomChatMessage copyWith({
    String? id,
    String? content,
    String? senderName,
    bool? mine,
    bool? system,
    int? messageType,
    String? sendTime,
    String? clientMessageId,
    String? messageSeq,
    String? roomId,
    String? localStatus,
    int? uploadProgress,
    bool clearUploadProgress = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    Uint8List? localImageBytes,
    bool clearLocalImageBytes = false,
    ChatAttachmentContent? localPreviewAttachment,
    bool clearLocalPreviewAttachment = false,
  }) {
    return RoomChatMessage(
      id: id ?? this.id,
      content: content ?? this.content,
      senderName: senderName ?? this.senderName,
      mine: mine ?? this.mine,
      system: system ?? this.system,
      messageType: messageType ?? this.messageType,
      sendTime: sendTime ?? this.sendTime,
      clientMessageId: clientMessageId ?? this.clientMessageId,
      messageSeq: messageSeq ?? this.messageSeq,
      roomId: roomId ?? this.roomId,
      localStatus: localStatus ?? this.localStatus,
      uploadProgress: clearUploadProgress
          ? null
          : (uploadProgress ?? this.uploadProgress),
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      localImageBytes: clearLocalImageBytes
          ? null
          : (localImageBytes ?? this.localImageBytes),
      localPreviewAttachment: clearLocalPreviewAttachment
          ? null
          : (localPreviewAttachment ?? this.localPreviewAttachment),
    );
  }
}
