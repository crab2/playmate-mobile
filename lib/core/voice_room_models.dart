enum CompanionInviteMode { instant, scheduled }

extension CompanionInviteModeLabel on CompanionInviteMode {
  String get label => switch (this) {
    CompanionInviteMode.instant => '实时邀约',
    CompanionInviteMode.scheduled => '预约时段',
  };
}

enum VoiceRoomKind { preSale, order, chat }

class VoiceRoomSession {
  const VoiceRoomSession({
    required this.id,
    required this.kind,
    required this.playerName,
    required this.companionId,
    required this.companionName,
    required this.companionAvatarAsset,
    required this.startedAt,
    required this.companionJoined,
    this.inviteId,
    this.orderNumber,
    this.appointmentLabel,
    this.orderId = '',
    this.roomId = '',
    this.chatRoomId = '',
    this.companionAvatarUrl = '',
    this.live = false,
    this.supportChat = false,
  });

  final String id;
  final VoiceRoomKind kind;
  final String playerName;
  final String companionId;
  final String companionName;
  final String companionAvatarAsset;
  final DateTime startedAt;
  final bool companionJoined;
  final String? inviteId;
  final String? orderNumber;
  final String? appointmentLabel;
  final String orderId;
  final String roomId;
  final String chatRoomId;
  final String companionAvatarUrl;
  final bool live;
  final bool supportChat;

  bool get canMinimize =>
      kind == VoiceRoomKind.preSale ||
      kind == VoiceRoomKind.order ||
      kind == VoiceRoomKind.chat;

  bool get usesFloatingBubble =>
      kind == VoiceRoomKind.order || kind == VoiceRoomKind.preSale;

  String get title => switch (kind) {
    VoiceRoomKind.preSale => '售前语音室',
    VoiceRoomKind.order => live ? '订单履约房' : '订单语音室',
    VoiceRoomKind.chat => supportChat
        ? '客服语音'
        : (companionName.isEmpty ? '聊天语音' : '$companionName · 语音'),
  };

  VoiceRoomSession copyWith({
    bool? companionJoined,
    String? chatRoomId,
  }) {
    return VoiceRoomSession(
      id: id,
      kind: kind,
      playerName: playerName,
      companionId: companionId,
      companionName: companionName,
      companionAvatarAsset: companionAvatarAsset,
      startedAt: startedAt,
      companionJoined: companionJoined ?? this.companionJoined,
      inviteId: inviteId,
      orderNumber: orderNumber,
      appointmentLabel: appointmentLabel,
      orderId: orderId,
      roomId: roomId,
      chatRoomId: chatRoomId ?? this.chatRoomId,
      companionAvatarUrl: companionAvatarUrl,
      live: live,
      supportChat: supportChat,
    );
  }
}
