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

class MessageVisibleRange {
  const MessageVisibleRange({required this.afterSeq, this.throughSeq});

  final String afterSeq;
  final String? throughSeq;
}

class RoomUnreadSummary {
  const RoomUnreadSummary({
    required this.unreadMessages,
    required this.unreadRooms,
    required this.unreadByRoomId,
  });

  final int unreadMessages;
  final int unreadRooms;
  final Map<String, int> unreadByRoomId;
}

class RoomReadReceipt {
  const RoomReadReceipt({
    required this.roomId,
    required this.unreadCount,
    this.lastReadMessageId = '',
    this.lastReadMessageSeq = '',
  });

  final String roomId;
  final int unreadCount;
  final String lastReadMessageId;
  final String lastReadMessageSeq;
}

class RoomMessagesPageResult {
  const RoomMessagesPageResult({
    required this.messages,
    required this.total,
    required this.hasMore,
    this.oldestSeq = '',
  });

  final List<RoomChatMessage> messages;
  final int total;
  final bool hasMore;
  final String oldestSeq;
}

bool isPositiveBigIntSeq(String? raw) {
  final text = raw?.trim() ?? '';
  return text.isNotEmpty && RegExp(r'^[1-9]\d*$').hasMatch(text);
}

bool isNonNegativeBigIntSeq(String? raw) {
  final text = raw?.trim() ?? '';
  return text.isNotEmpty && RegExp(r'^\d+$').hasMatch(text);
}

int compareBigIntSeq(String? left, String? right) {
  final a = isNonNegativeBigIntSeq(left) ? BigInt.parse(left!.trim()) : null;
  final b = isNonNegativeBigIntSeq(right) ? BigInt.parse(right!.trim()) : null;
  if (a == null && b == null) return 0;
  if (a == null) return -1;
  if (b == null) return 1;
  return a.compareTo(b);
}

bool isSeqWithinVisibleRanges(
  String? messageSeq,
  List<MessageVisibleRange> ranges,
) {
  if (!isNonNegativeBigIntSeq(messageSeq)) return false;
  final seq = BigInt.parse(messageSeq!.trim());
  for (final range in ranges) {
    if (!isNonNegativeBigIntSeq(range.afterSeq)) continue;
    if (range.throughSeq != null && !isNonNegativeBigIntSeq(range.throughSeq)) {
      continue;
    }
    final after = BigInt.parse(range.afterSeq.trim());
    final through = range.throughSeq == null
        ? null
        : BigInt.parse(range.throughSeq!.trim());
    if (seq > after && (through == null || seq <= through)) {
      return true;
    }
  }
  return false;
}

class OrderRoomSnapshot {
  const OrderRoomSnapshot({
    required this.id,
    required this.name,
    this.chatRoomId = '',
    this.orderId = '',
    this.orderNo = '',
    this.members = const [],
    this.availableActions = const [],
    this.orderActions = const [],
    this.canReadMessages,
    this.version = 0,
    this.status = '',
    this.roomPhase = '',
    this.roomType = '',
    this.roomPurpose = '',
    this.displayType = '',
    this.roomCategory = '',
    this.roomCategoryLabel = '',
    this.contextLabel = '',
    this.joined = true,
    this.permissions = const [],
    this.memberCount,
    this.onlineCount = 0,
    this.unreadCount = 0,
    this.lastCommunicationTime = '',
    this.lastMessagePreview = '',
    this.roomAccessMode = 1,
    this.historyMaxMessageSeq = '',
    this.messageVisibilityVersion = 0,
    this.messageVisibleRanges = const [],
    this.auditionQueueVersion = 0,
    this.auditionQueuePaused = false,
  });

  final String id;
  final String name;
  final String chatRoomId;
  final String orderId;
  final String orderNo;
  final List<OrderRoomMember> members;
  final List<String> availableActions;
  final List<String> orderActions;
  final bool? canReadMessages;
  final int version;
  final String status;
  final String roomPhase;
  final String roomType;
  final String roomPurpose;
  final String displayType;
  final String roomCategory;
  final String roomCategoryLabel;
  final String contextLabel;
  final bool joined;
  final List<String> permissions;
  final int? memberCount;
  final int onlineCount;
  final int unreadCount;
  final String lastCommunicationTime;
  final String lastMessagePreview;
  final int roomAccessMode;
  final String historyMaxMessageSeq;
  final int messageVisibilityVersion;
  final List<MessageVisibleRange> messageVisibleRanges;
  final int auditionQueueVersion;
  final bool auditionQueuePaused;

  bool get isHistoryOnly => roomAccessMode == 2;

  bool get isRetiredAfterSale =>
      roomPurpose.toUpperCase() == 'AFTER_SALE' ||
      roomCategory.toUpperCase() == 'AFTER_SALE' ||
      displayType.toUpperCase() == 'AFTER_SALE';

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

  bool get isAuditionRoom =>
      roomPurpose.toUpperCase() == 'AUDITION' ||
      roomCategory.toUpperCase() == 'FIND_PLAYMATE' ||
      roomCategoryLabel.trim() == '语音找人';

  bool get isOrderFulfillmentRoom =>
      isHistoryOnly ||
      roomPurpose.toUpperCase() == 'ORDER_FULFILLMENT' ||
      roomPurpose.toUpperCase() == 'DISPATCH_CONTACT' ||
      roomPurpose.toUpperCase() == 'ORDER_CONTACT' ||
      roomCategory.toUpperCase() == 'ORDER_FULFILLMENT' ||
      roomCategoryLabel.trim() == '订单履约';

  /// 私聊：一对一对话（包含陪玩/玩家私聊、售前一对一和客服一对一接待）。
  bool get isPrivateConversation {
    if (isHistoryOnly || isRetiredAfterSale) return false;
    if (isAuditionRoom || isOrderFulfillmentRoom) return false;
    final normalizedType = roomType.toUpperCase();
    if (normalizedType == 'GROUP' || normalizedType == 'PARTY') return false;
    final normalizedCategory = roomCategory.toUpperCase();
    final normalizedLabel = roomCategoryLabel.trim();
    if (normalizedCategory == 'ONE_ON_ONE' || normalizedLabel == '一对一') {
      return true;
    }
    final normalizedPurpose = roomPurpose.toUpperCase();
    if (normalizedPurpose == 'PLAYMATE_PRIVATE' ||
        normalizedPurpose == 'PRE_SALES' ||
        normalizedPurpose == 'CUSTOMER_SERVICE') {
      return true;
    }
    if (contextLabel.startsWith('pm-private:') ||
        contextLabel.startsWith('playmate-profile:') ||
        contextLabel.startsWith('cs-profile:') ||
        contextLabel.contains(':cs-profile:')) {
      return true;
    }
    return normalizedType == 'ONE_ON_ONE';
  }

  /// 群聊：订单履约群、语音找人/试音群、组队/派对群和历史履约只读房。
  bool get isGroupConversation => !isRetiredAfterSale && !isPrivateConversation;

  bool get isSupportRoom =>
      roomPurpose.toUpperCase() == 'CUSTOMER_SERVICE' ||
      contextLabel.startsWith('cs-profile:') ||
      contextLabel.contains(':cs-profile:') ||
      (isPrivateConversation &&
          members.any(
            (member) =>
                member.inRoom && (member.userType == 1 || member.role == '客服'),
          ));

  bool get isOneOnOneChatRoom =>
      !isSupportRoom &&
      (roomPurpose.toUpperCase() == 'PLAYMATE_PRIVATE' ||
          contextLabel.startsWith('pm-private:') ||
          contextLabel.startsWith('playmate-profile:') ||
          (roomPurpose.toUpperCase() == 'PRE_SALES' &&
              !contextLabel.startsWith('cs-profile:') &&
              !contextLabel.contains(':cs-profile:')));

  bool get isClosed {
    final normalizedStatus = status.toUpperCase();
    final normalizedPhase = roomPhase.toUpperCase();
    return normalizedStatus == 'CLOSED' ||
        normalizedStatus == 'ENDED' ||
        normalizedPhase == 'CLOSED';
  }

  bool get isSuspended {
    final fulfillmentAllowed =
        isOrderFulfillmentRoom &&
        !isClosed &&
        permissions.contains('USE_RTC') &&
        availableActions.contains('SEND_MESSAGE');
    if (fulfillmentAllowed) return false;
    final normalizedPhase = roomPhase.toUpperCase();
    return normalizedPhase == 'SUSPENDED' || normalizedPhase == 'READ_ONLY';
  }

  int get resolvedMemberCount {
    if (isHistoryOnly) return 0;
    if (memberCount != null && memberCount! > 0) return memberCount!;
    return members.where((member) => member.inRoom).length;
  }

  bool get canSendMessages =>
      !isHistoryOnly &&
      !isClosed &&
      availableActions.contains('SEND_MESSAGE');

  bool isMessageVisible(RoomChatMessage message) {
    if (isHistoryOnly) {
      if (message.isSending || message.isFailed) return false;
      if (!isNonNegativeBigIntSeq(message.messageSeq) ||
          !isNonNegativeBigIntSeq(historyMaxMessageSeq)) {
        return false;
      }
      if (BigInt.parse(message.messageSeq.trim()) >
          BigInt.parse(historyMaxMessageSeq.trim())) {
        return false;
      }
    }
    if (messageVisibilityVersion == 1) {
      if (message.isSending || message.isFailed) return !isHistoryOnly;
      return isSeqWithinVisibleRanges(message.messageSeq, messageVisibleRanges);
    }
    return true;
  }

  String? get supportProfileAgentId {
    if (!contextLabel.startsWith('cs-profile:')) return null;
    final parts = contextLabel.split(':');
    if (parts.length < 2 || parts[1].isEmpty) return null;
    return parts[1];
  }

  OrderRoomSnapshot copyWith({
    String? name,
    List<OrderRoomMember>? members,
    String? chatRoomId,
    bool? joined,
    String? status,
    String? roomPhase,
    int? memberCount,
    int? onlineCount,
    int? unreadCount,
    String? lastCommunicationTime,
    String? lastMessagePreview,
    int? roomAccessMode,
    String? historyMaxMessageSeq,
    int? messageVisibilityVersion,
    List<MessageVisibleRange>? messageVisibleRanges,
    List<String>? availableActions,
  }) {
    return OrderRoomSnapshot(
      id: id,
      name: name ?? this.name,
      chatRoomId: chatRoomId ?? this.chatRoomId,
      orderId: orderId,
      orderNo: orderNo,
      members: members ?? this.members,
      availableActions: availableActions ?? this.availableActions,
      orderActions: orderActions,
      canReadMessages: canReadMessages,
      version: version,
      status: status ?? this.status,
      roomPhase: roomPhase ?? this.roomPhase,
      roomType: roomType,
      roomPurpose: roomPurpose,
      displayType: displayType,
      roomCategory: roomCategory,
      roomCategoryLabel: roomCategoryLabel,
      contextLabel: contextLabel,
      joined: joined ?? this.joined,
      permissions: permissions,
      memberCount: memberCount ?? this.memberCount,
      onlineCount: onlineCount ?? this.onlineCount,
      unreadCount: unreadCount ?? this.unreadCount,
      lastCommunicationTime:
          lastCommunicationTime ?? this.lastCommunicationTime,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      roomAccessMode: roomAccessMode ?? this.roomAccessMode,
      historyMaxMessageSeq: historyMaxMessageSeq ?? this.historyMaxMessageSeq,
      messageVisibilityVersion:
          messageVisibilityVersion ?? this.messageVisibilityVersion,
      messageVisibleRanges: messageVisibleRanges ?? this.messageVisibleRanges,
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
    this.senderUserType = 0,
    this.senderAvatarUrl = '',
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
  final int senderUserType;
  final String senderAvatarUrl;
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
    int? senderUserType,
    String? senderAvatarUrl,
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
      senderUserType: senderUserType ?? this.senderUserType,
      senderAvatarUrl: senderAvatarUrl ?? this.senderAvatarUrl,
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
