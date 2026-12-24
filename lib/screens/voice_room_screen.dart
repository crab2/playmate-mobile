import 'dart:async';

import 'package:flutter/material.dart';
import 'player_guest_manager.dart';
import 'package:uuid/uuid.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/mock_data.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/voice_room_models.dart';
import '../features/chat/chat_attachment_models.dart';
import '../features/chat/chat_presets.dart';
import '../features/chat/meme_sticker_repository.dart';
import '../features/orders/order_service_timing.dart';
import '../features/orders/room_models.dart';
import '../widgets/chat/chat_composer_bar.dart';
import '../widgets/chat/chat_image_source_sheet.dart';
import '../widgets/chat/chat_message_content.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import '../widgets/voice_room_aurora_backdrop.dart';
import '../widgets/voice_room_exit_dialog.dart';
import '../widgets/voice_room_start_card.dart';
import 'service_detail_screen.dart';

abstract final class _RoomTone {
  static const bgBottom = OriginColors.bg;
  static const glass = Color(0xEBFFFFFF);
  static const glassStrong = OriginColors.surface;
  static const chip = Color(0xE8FFFFFF);
  static const gold = OriginColors.signal;
  static const goldText = OriginColors.ink;
  static const online = TwitchDiscoveryColors.supportMint;
  static const chat = OriginColors.text;
  static const muted = OriginColors.secondary;
  static const nameGold = OriginColors.goldDeep;
}

class VoiceRoomScreen extends StatefulWidget {
  const VoiceRoomScreen({super.key});

  @override
  State<VoiceRoomScreen> createState() => _VoiceRoomScreenState();
}

class _VoiceRoomScreenState extends State<VoiceRoomScreen> {
  final _messageController = TextEditingController();
  final List<RoomChatMessage> _messages = [];
  final Set<String> _favoritedStickerIds = {};
  String? _favoriteBusyMessageId;
  String? _selectedCompanionId;
  bool _handledPop = false;
  bool _confirmStartOpen = false;
  bool _exitDialogOpen = false;
  String? _observedStartOrderId;
  VoiceRoomStartStage? _observedStartStage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ClubScope.maybeOf(context);
      if (state != null && state.voiceRoomMinimized) {
        state.expandVoiceRoom();
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final session = state.activeVoiceRoom;
    if (session == null) {
      return const DetailScaffold(
        title: '语音房间',
        body: Center(child: Text('语音已结束')),
      );
    }
    _selectedCompanionId ??= session.companionId;
    final isPreSale = session.kind == VoiceRoomKind.preSale;
    final liveRoom = session.live;
    final seats = _seatsFor(state, session, liveRoom);
    final speakingCount = seats.where((seat) => seat.speaking).length;
    final animate = Theme.of(context).platform != TargetPlatform.iOS;
    final statusLine = _statusLine(state, session, isPreSale, liveRoom);
    final activeOrder = state.activeVoiceRoomOrder;
    final isFulfillmentRoom =
        liveRoom &&
        session.kind == VoiceRoomKind.order &&
        state.activeOrderRoom?.roomPurpose != 'AUDITION';
    final startStage = state.voiceRoomStartStage;
    final startOrder = state.voiceRoomStartOrder;
    _observeServiceStartTransition(activeOrder, startStage);
    final compactStartCard =
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        MediaQuery.sizeOf(context).height < 620;

    return PopScope<void>(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop || _handledPop) return;
        _handledPop = true;
        state.minimizeVoiceRoom();
      },
      child: AppFrame(
        child: Scaffold(
          backgroundColor: _RoomTone.bgBottom,
          resizeToAvoidBottomInset: true,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (animate && speakingCount == 0)
                ValueListenableBuilder<Set<String>>(
                  valueListenable: state.speakers,
                  builder: (_, ids, _) => VoiceRoomAuroraBackdrop(
                    voiceOnline: state.isVoiceOnline,
                    speakingCount: ids.length,
                  ),
                )
              else
                VoiceRoomAuroraBackdrop(
                  animate: animate,
                  voiceOnline: state.isVoiceOnline,
                  speakingCount: speakingCount,
                ),
              SafeArea(
                child: Column(
                  children: [
                    if (isFulfillmentRoom &&
                        state.activeOrderRoom?.availableActions.contains(
                              'INVITE_ORDER_GUEST',
                            ) ==
                            true)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => openGuestManager(
                            context,
                            state,
                            state.activeOrderRoom!.id,
                          ),
                          icon: const Icon(Icons.group_add_outlined),
                          label: const Text('同行邀请'),
                        ),
                      ),
                    _RoomHeader(
                      session: session,
                      isPreSale: isPreSale,
                      gameLabel: _gameLabel(state, session),
                      timer: _TimerPill(
                        startedAt: isFulfillmentRoom ? null : session.startedAt,
                        timing: isFulfillmentRoom
                            ? activeOrder?.serviceTiming
                            : null,
                      ),
                      onClose: _minimize,
                      onEnd: _confirmExitRoom,
                      onMembers: () => _showMembers(seats),
                      onRules: () => _showRoomRules(context, isPreSale),
                      onPickCompanion: isPreSale
                          ? () => _showCompanionPicker(session)
                          : null,
                    ),
                    const SizedBox(height: 18),
                    _MicRow(seats: seats),
                    const SizedBox(height: 12),
                    _SpeakingBadge(count: speakingCount),
                    if (startOrder != null &&
                        startStage != VoiceRoomStartStage.none)
                      VoiceRoomStartCard(
                        stage: startStage,
                        order: startOrder,
                        companionName: startOrder.playmateName.isNotEmpty
                            ? startOrder.playmateName
                            : session.companionName,
                        canRequest: state.canRequestVoiceRoomStart,
                        canCancel: state.canCancelVoiceRoomStartRequest,
                        busy: state.orderBusy,
                        dialogOpen: _confirmStartOpen,
                        compact: compactStartCard,
                        onRequestStart: () =>
                            _requestStart(state, startOrder, session),
                        onCancelStart: () =>
                            _cancelStartRequest(state, startOrder),
                      ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _ChatPane(
                        isPreSale: isPreSale,
                        statusLine: statusLine,
                        companionName: session.companionName,
                        companionJoined: session.companionJoined,
                        liveMessages: liveRoom ? state.roomMessages : const [],
                        localMessages: liveRoom ? const [] : _messages,
                        apiBaseUrl: state.apiBaseUrl,
                        favoritedStickerIds: _favoritedStickerIds,
                        favoriteBusyMessageId: _favoriteBusyMessageId,
                        onFavoriteSticker: liveRoom && state.isLive
                            ? _favoriteBubbleSticker
                            : null,
                        onCancelUpload: liveRoom
                            ? (msg) => state.cancelActiveRoomUpload(
                                msg.clientMessageId,
                              )
                            : null,
                        onRetryMessage: liveRoom
                            ? (msg) => _retryActiveMessage(msg)
                            : null,
                        failed: liveRoom && state.voicePhase == 'failed',
                        voiceOnline: state.isVoiceOnline,
                        microphoneMuted: state.voiceMicrophoneMuted,
                        onRetry: state.retryOrderVoice,
                      ),
                    ),
                    if (isPreSale)
                      _BookBar(onPressed: () => _selectAndBook(session)),
                    // 语音订单房属于多人群聊，按规则不提供送礼物入口，仅保留表情与图片发送。
                    ChatComposerBar(
                      controller: _messageController,
                      hintText: '说点什么...',
                      onSend: _sendMessage,
                      shortcuts: roomChatShortcuts,
                      userId: state.currentUser?.id ?? '',
                      stickerRepository: liveRoom && state.isLive
                          ? state.memeStickers
                          : null,
                      onSelectSticker: liveRoom && state.isLive
                          ? _sendSticker
                          : null,
                      onPickImages: _pickAndSendImages,
                      fieldKey: const Key('voice-message-field'),
                      sendButtonKey: const Key('voice-send-button'),
                      compactSendIcon: true,
                      backgroundColor: _RoomTone.glassStrong,
                      trailingActions: [
                        _CircleBtn(
                          icon: state.voiceSpeakerEnabled
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                          tooltip: state.voiceSpeakerEnabled ? '扬声器' : '听筒',
                          active: state.voiceSpeakerEnabled,
                          onPressed: state.toggleVoiceSpeaker,
                        ),
                        _CircleBtn(
                          key: const Key('voice-mute-button'),
                          icon:
                              (state.voiceMicrophoneMuted ||
                                  !state.isVoiceOnline)
                              ? Icons.mic_off_rounded
                              : Icons.mic_rounded,
                          tooltip: !state.isVoiceOnline
                              ? '开启语音'
                              : state.voiceMicrophoneMuted
                              ? '开启麦克风'
                              : '关闭麦克风',
                          danger:
                              state.voiceMicrophoneMuted ||
                              !state.isVoiceOnline,
                          onPressed: _toggleMicrophone,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<_SeatView> _seatsFor(
    ClubState state,
    VoiceRoomSession session,
    bool liveRoom,
  ) {
    final liveMembers = state.activeOrderRoom?.members ?? [];
    if (liveRoom) {
      return [
        for (final member in liveMembers)
          _SeatView(
            name: member.name,
            role: member.role,
            speaking:
                _memberVoiceOnline(state, member) &&
                (member.userId != state.currentUser?.id ||
                    !state.voiceMicrophoneMuted),
            online: _memberVoiceOnline(state, member),
            host: member.role == '陪玩',
            avatarUrl: member.avatarUrl,
            icon: member.role == '陪玩'
                ? Icons.headset_mic_rounded
                : Icons.person_rounded,
          ),
      ];
    }
    return [
      if (session.kind == VoiceRoomKind.order)
        const _SeatView(
          name: '客服',
          role: '客服',
          speaking: true,
          online: true,
          host: false,
          icon: Icons.support_agent_rounded,
        ),
      _SeatView(
        name: session.companionName,
        role: '陪玩',
        speaking: session.companionJoined,
        online: session.companionJoined,
        host: true,
        avatarAsset: session.companionAvatarAsset,
        avatarUrl: session.companionAvatarUrl,
        icon: Icons.headset_mic_rounded,
      ),
      _SeatView(
        name: session.playerName,
        role: '玩家（我）',
        speaking: state.isVoiceOnline && !state.voiceMicrophoneMuted,
        online: state.isVoiceOnline,
        host: false,
        icon: Icons.person_rounded,
      ),
    ];
  }

  String _statusLine(
    ClubState state,
    VoiceRoomSession session,
    bool isPreSale,
    bool liveRoom,
  ) {
    if (isPreSale) {
      return session.companionJoined ? '陪玩已加入，正在沟通' : '邀约已送达，等待陪玩加入';
    }
    if (liveRoom) {
      if (state.voiceStatusLabel.isNotEmpty) return state.voiceStatusLabel;
      return session.companionJoined ? '已进入订单房，陪玩已在房间' : '已进入订单房，等待陪玩加入';
    }
    if (!state.isVoiceOnline) {
      return state.voiceStatusLabel.isNotEmpty
          ? state.voiceStatusLabel
          : '语音未开启';
    }
    return '订单服务进行中';
  }

  bool _memberVoiceOnline(ClubState state, OrderRoomMember member) {
    final selfId = state.currentUser?.id ?? '';
    if (selfId.isNotEmpty && member.userId == selfId) {
      return state.isVoiceOnline;
    }
    return member.voiceOnline;
  }

  String _gameLabel(ClubState state, VoiceRoomSession session) {
    if (session.orderId.isNotEmpty) {
      final orderGame = state.orderById(session.orderId)?.gameName.trim() ?? '';
      if (orderGame.isNotEmpty) return orderGame;
    }
    for (final item in state.companions) {
      if (item.id == session.companionId && item.games.isNotEmpty) {
        return item.games.first;
      }
    }
    final appointment = session.appointmentLabel;
    if (appointment != null && appointment.isNotEmpty) return appointment;
    return '电竞陪玩';
  }

  Future<void> _toggleMicrophone() async {
    try {
      await ClubScope.of(context).toggleVoiceMicrophone();
    } catch (_) {
      if (mounted) showOriginMessage(context, '麦克风切换失败，请重试');
    }
  }

  void _observeServiceStartTransition(
    ClubOrder? activeOrder,
    VoiceRoomStartStage stage,
  ) {
    final orderId = activeOrder?.id;
    final transitionedToInService =
        orderId != null &&
        _observedStartOrderId == orderId &&
        _observedStartStage != null &&
        _observedStartStage != VoiceRoomStartStage.none &&
        stage == VoiceRoomStartStage.none &&
        activeOrder?.status == '服务中';
    _observedStartOrderId = orderId;
    _observedStartStage = stage;
    if (transitionedToInService) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showOriginMessage(context, '陪玩已确认开始，订单已正式进入服务中');
        }
      });
    }
  }

  Future<void> _requestStart(
    ClubState state,
    ClubOrder order,
    VoiceRoomSession session,
  ) async {
    if (_confirmStartOpen || state.orderBusy) return;
    setState(() => _confirmStartOpen = true);
    try {
      final companionName = order.playmateName.isNotEmpty
          ? order.playmateName
          : session.companionName;
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => VoiceRoomStartConfirmDialog(
          state: state,
          order: order,
          companionName: companionName,
        ),
      );
      if (confirmed == true && mounted) {
        showOriginMessage(context, '已通知陪玩开始服务，等待对方确认');
      }
    } finally {
      if (mounted) setState(() => _confirmStartOpen = false);
    }
  }

  Future<void> _cancelStartRequest(ClubState state, ClubOrder order) async {
    if (_confirmStartOpen || state.orderBusy) return;
    setState(() => _confirmStartOpen = true);
    try {
      final cancelled = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => VoiceRoomCancelStartDialog(state: state, order: order),
      );
      if (cancelled == true && mounted) {
        showOriginMessage(context, '已取消开始通知，可随时重新确认');
      }
    } finally {
      if (mounted) setState(() => _confirmStartOpen = false);
    }
  }

  void _sendMessage() {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;
    final state = ClubScope.of(context);
    _messageController.clear();
    if (state.activeVoiceRoom?.live == true) {
      state.sendActiveRoomMessage(message).catchError((error) {
        if (!mounted) return;
        final text = error is ApiError ? error.message : '消息发送失败，请稍后重试';
        showOriginMessage(context, text);
      });
      return;
    }
    setState(
      () => _messages.add(
        RoomChatMessage(
          id: const Uuid().v4(),
          content: message,
          senderName: '我',
          mine: true,
        ),
      ),
    );
  }

  Future<void> _sendSticker(MemeSticker sticker) async {
    final state = ClubScope.of(context);
    try {
      await state.sendActiveRoomSticker(sticker);
    } catch (error) {
      if (!mounted) return;
      final text = error is ApiError ? error.message : '表情发送失败，请重试';
      showOriginMessage(context, text);
    }
  }

  Future<void> _pickAndSendImages() async {
    final state = ClubScope.of(context);
    List<ChatPickedImage> picked;
    try {
      picked = await pickChatImages(context, state.chatImagePicker);
    } catch (_) {
      if (mounted) showOriginMessage(context, '读取图片失败，请重试');
      return;
    }
    if (!mounted || picked.isEmpty) return;
    if (picked.length > chatMaxBatchImages) {
      showOriginMessage(context, '每次最多选择 $chatMaxBatchImages 张图片');
      return;
    }
    for (final image in picked) {
      final invalid = validateChatImage(
        bytes: image.bytes,
        fileName: image.fileName,
        mimeType: image.mimeType,
      );
      if (invalid != null) {
        showOriginMessage(context, invalid);
        return;
      }
    }
    if (state.activeVoiceRoom?.live == true) {
      for (final image in picked) {
        unawaited(
          state.sendActiveRoomImage(image).catchError((error) {
            if (!mounted) return;
            final text = error is ApiError ? error.message : '图片发送失败，请重试';
            showOriginMessage(context, text);
          }),
        );
      }
      return;
    }
    setState(() {
      for (final image in picked) {
        _messages.add(
          RoomChatMessage(
            id: const Uuid().v4(),
            content: '',
            senderName: '我',
            mine: true,
            messageType: 4,
            localImageBytes: image.bytes,
          ),
        );
      }
    });
  }

  void _retryActiveMessage(RoomChatMessage message) {
    final state = ClubScope.of(context);
    unawaited(
      state.retryActiveRoomMessage(message.clientMessageId).catchError((error) {
        if (!mounted) return;
        final text = error is ApiError ? error.message : '发送失败，请重试';
        showOriginMessage(context, text);
      }),
    );
  }

  Future<void> _favoriteBubbleSticker(
    RoomChatMessage message,
    String stickerId,
  ) async {
    final stickers = ClubScope.of(context).memeStickers;
    if (stickers == null || _favoriteBusyMessageId != null) return;
    setState(() => _favoriteBusyMessageId = message.id);
    try {
      await stickers.setFavorite(stickerId, true);
      if (!mounted) return;
      setState(() => _favoritedStickerIds.add(stickerId));
      showOriginMessage(context, '已收藏表情包');
    } catch (error) {
      if (mounted) {
        showOriginMessage(
          context,
          error is ApiError ? error.message : '收藏表情包失败，请稍后重试',
        );
      }
    } finally {
      if (mounted) setState(() => _favoriteBusyMessageId = null);
    }
  }

  void _minimize() {
    final state = ClubScope.of(context);
    if (!state.minimizeVoiceRoom()) return;
    _handledPop = true;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  Future<void> _confirmExitRoom() async {
    if (_exitDialogOpen) return;
    final session = ClubScope.of(context).activeVoiceRoom;
    if (session == null) return;
    setState(() => _exitDialogOpen = true);
    try {
      final action = await showVoiceRoomExitDialog(
        context,
        isPreSale: session.kind == VoiceRoomKind.preSale,
        isFulfillmentRoom:
            session.live &&
            session.kind == VoiceRoomKind.order &&
            ClubScope.of(context).activeOrderRoom?.roomPurpose != 'AUDITION',
      );
      if (!mounted || action == null) return;
      switch (action) {
        case VoiceRoomExitAction.minimize:
          _minimize();
        case VoiceRoomExitAction.leave:
          _endRoom();
      }
    } finally {
      if (mounted) setState(() => _exitDialogOpen = false);
    }
  }

  void _endRoom() {
    _handledPop = true;
    ClubScope.of(context).endVoiceRoom();
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  void _selectAndBook(VoiceRoomSession session) {
    final selectedId = _selectedCompanionId ?? session.companionId;
    final companion = MockData.companions.firstWhere(
      (item) => item.id == selectedId,
      orElse: () => MockData.companions.firstWhere(
        (item) => item.id == session.companionId,
      ),
    );
    final services = MockData.services.where((service) {
      return companion.games.any(
        (game) => service.game.contains(game.split(' ').first),
      );
    }).toList();
    if (services.isEmpty) {
      showOriginMessage(context, '该陪玩当前没有可售服务');
      return;
    }
    _handledPop = true;
    ClubScope.of(context).endVoiceRoom();
    final theme = Theme.of(context);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => Theme(
          data: theme,
          child: ServiceDetailScreen(
            service: services.first,
            initialCompanion: companion,
            initialSchedule: session.appointmentLabel,
          ),
        ),
      ),
    );
  }

  Future<void> _showRoomRules(BuildContext context, bool isPreSale) {
    return showTwitchModalSheet<void>(
      context,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('房间公告', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              Text(
                isPreSale
                    ? '售前语音仅用于确认沟通方式与服务意向，双方都可最小化房间继续浏览。'
                    : '订单语音用于当前履约。可点击右上角最小化保持后台通话，退出房间后可从订单页面再次进入。',
                style: const TextStyle(color: _RoomTone.muted, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMembers(List<_SeatView> seats) {
    return showTwitchModalSheet<void>(
      context,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '房间成员',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              for (final seat in seats)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    seat.icon,
                    color: seat.online ? _RoomTone.online : _RoomTone.muted,
                  ),
                  title: Text(seat.name),
                  subtitle: Text(
                    '${seat.role}${seat.speaking ? ' · 发言中' : ''}',
                    style: const TextStyle(color: _RoomTone.muted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCompanionPicker(VoiceRoomSession session) {
    return showTwitchModalSheet<void>(
      context,
      builder: (context) {
        final candidates = <Companion>[
          MockData.companions.firstWhere(
            (item) => item.id == session.companionId,
          ),
          ...MockData.companions
              .where(
                (item) =>
                    item.id != session.companionId &&
                    item.availability == CompanionAvailability.online,
              )
              .take(2),
        ];
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '指定陪玩',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  '语音结束前可调整下单时指定的陪玩',
                  style: TextStyle(color: _RoomTone.muted, fontSize: 12),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: candidates
                      .map(
                        (item) => TwitchCategoryPill(
                          label: item.name,
                          selected: _selectedCompanionId == item.id,
                          selectedColor: OriginColors.signal,
                          selectedTextColor: OriginColors.ink,
                          onTap: () {
                            setState(() => _selectedCompanionId = item.id);
                            Navigator.pop(context);
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RoomHeader extends StatelessWidget {
  const _RoomHeader({
    required this.session,
    required this.isPreSale,
    required this.gameLabel,
    required this.timer,
    required this.onClose,
    required this.onEnd,
    required this.onMembers,
    required this.onRules,
    this.onPickCompanion,
  });

  final VoiceRoomSession session;
  final bool isPreSale;
  final String gameLabel;
  final Widget timer;
  final VoidCallback onClose;
  final VoidCallback onEnd;
  final VoidCallback onMembers;
  final VoidCallback onRules;
  final VoidCallback? onPickCompanion;

  @override
  Widget build(BuildContext context) {
    final roomNo =
        session.orderNumber ??
        (session.roomId.isNotEmpty ? session.roomId : session.id);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 6, 0),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            session.companionName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: OriginColors.text,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        RepaintBoundary(child: timer),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '游戏 | $gameLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _RoomTone.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: '房间成员',
                onPressed: onMembers,
                icon: const Icon(
                  Icons.person_outline_rounded,
                  color: OriginColors.text,
                ),
              ),
              IconButton(
                key: const Key('minimize-voice-room'),
                tooltip: '最小化语音房',
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, color: OriginColors.text),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              const Spacer(),
              Text(
                '房间号 $roomNo',
                style: const TextStyle(color: _RoomTone.muted, fontSize: 11),
              ),
              const SizedBox(width: 10),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const _GlassChip(
                        icon: Icons.mic_none_rounded,
                        label: '自由模式',
                      ),
                      const SizedBox(width: 8),
                      _GlassChip(
                        icon: Icons.campaign_outlined,
                        label: '公告',
                        onTap: onRules,
                      ),
                      const SizedBox(width: 8),
                      _GlassChip(label: session.title),
                      if (onPickCompanion != null) ...[
                        const SizedBox(width: 8),
                        _GlassChip(
                          icon: Icons.swap_horiz_rounded,
                          label: '指定陪玩',
                          onTap: onPickCompanion,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                key: const Key('voice-end-button'),
                onPressed: onEnd,
                style: TextButton.styleFrom(
                  foregroundColor: isPreSale
                      ? _RoomTone.muted
                      : OriginColors.danger,
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(isPreSale ? '结束' : '退出房间'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimerPill extends StatefulWidget {
  const _TimerPill({this.startedAt, this.timing});

  final DateTime? startedAt;
  final OrderServiceTiming? timing;

  @override
  State<_TimerPill> createState() => _TimerPillState();
}

class _TimerPillState extends State<_TimerPill> with WidgetsBindingObserver {
  Timer? _timer;
  bool _visible = false;
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.of(context);
    _syncTimer();
  }

  @override
  void didUpdateWidget(_TimerPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _syncTimer();
    if (_resumed) setState(() {});
  }

  void _syncTimer() {
    final running =
        widget.startedAt != null ||
        widget.timing?.status == OrderServiceTimingStatus.running;
    if (_visible && running && _resumed) {
      _timer ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.startedAt;
    final elapsed = start == null
        ? widget.timing?.elapsed
        : DateTime.now().difference(start);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _RoomTone.gold,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        elapsed == null ? '—' : formatServiceElapsed(elapsed),
        key: const Key('voice-room-timer'),
        style: const TextStyle(
          color: _RoomTone.goldText,
          fontSize: 13,
          fontWeight: FontWeight.w900,
          height: 1,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.label, this.icon, this.onTap});

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: _RoomTone.chip,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: OriginColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: OriginColors.text),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              color: OriginColors.text,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return child;
    return GestureDetector(onTap: onTap, child: child);
  }
}

class _SeatView {
  const _SeatView({
    required this.name,
    required this.role,
    required this.speaking,
    required this.online,
    required this.host,
    this.avatarAsset = '',
    this.avatarUrl = '',
    this.icon = Icons.person_rounded,
  });

  final String name;
  final String role;
  final bool speaking;
  final bool online;
  final bool host;
  final String avatarAsset;
  final String avatarUrl;
  final IconData icon;
}

class _MicRow extends StatelessWidget {
  const _MicRow({required this.seats});

  final List<_SeatView> seats;

  @override
  Widget build(BuildContext context) {
    final visible = seats.take(4).toList();
    return Padding(
      key: const Key('voice-mic-row'),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final seat in visible)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: _MicSeat(seat: seat, compact: visible.length >= 4),
              ),
            ),
        ],
      ),
    );
  }
}

class _MicSeat extends StatelessWidget {
  const _MicSeat({required this.seat, this.compact = false});

  final _SeatView seat;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final avatarSize = compact ? 68.0 : 80.0;
    return SizedBox(
      key: Key('voice-seat-${seat.name}'),
      width: compact ? 76 : 92,
      child: Column(
        children: [
          SizedBox(
            width: avatarSize,
            height: avatarSize,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: seat.speaking
                            ? _RoomTone.online
                            : TwitchDiscoveryColors.pillBorder,
                        width: seat.speaking ? 2.5 : 1.4,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: ClipOval(child: _avatar(avatarSize - 8)),
                    ),
                  ),
                ),
                Positioned(
                  right: 3,
                  bottom: 3,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: seat.online
                          ? _RoomTone.online
                          : OriginColors.muted,
                      shape: BoxShape.circle,
                      border: Border.all(color: OriginColors.surface, width: 2),
                    ),
                  ),
                ),
                if (seat.host)
                  const Positioned(
                    left: 0,
                    bottom: 0,
                    child: Icon(
                      Icons.workspace_premium_rounded,
                      color: _RoomTone.nameGold,
                      size: 18,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            seat.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: OriginColors.text,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            seat.role,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _RoomTone.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _avatar(double size) {
    return OriginMedia(
      url: seat.avatarUrl,
      asset: seat.avatarAsset,
      width: size,
      height: size,
      fit: BoxFit.cover,
      placeholderIcon: seat.icon,
    );
  }
}

class _SpeakingBadge extends StatelessWidget {
  const _SpeakingBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _RoomTone.chip,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$count人发言',
        key: const Key('voice-speaking-count'),
        style: const TextStyle(color: _RoomTone.muted, fontSize: 12),
      ),
    );
  }
}

class _ChatPane extends StatelessWidget {
  const _ChatPane({
    required this.isPreSale,
    required this.statusLine,
    required this.companionName,
    required this.companionJoined,
    required this.liveMessages,
    required this.localMessages,
    required this.apiBaseUrl,
    required this.favoritedStickerIds,
    required this.favoriteBusyMessageId,
    required this.failed,
    required this.voiceOnline,
    required this.microphoneMuted,
    required this.onRetry,
    this.onFavoriteSticker,
    this.onCancelUpload,
    this.onRetryMessage,
  });

  final bool isPreSale;
  final String statusLine;
  final String companionName;
  final bool companionJoined;
  final List<RoomChatMessage> liveMessages;
  final List<RoomChatMessage> localMessages;
  final String apiBaseUrl;
  final Set<String> favoritedStickerIds;
  final String? favoriteBusyMessageId;
  final Future<void> Function(RoomChatMessage message, String stickerId)?
  onFavoriteSticker;
  final ValueChanged<RoomChatMessage>? onCancelUpload;
  final ValueChanged<RoomChatMessage>? onRetryMessage;
  final bool failed;
  final bool voiceOnline;
  final bool microphoneMuted;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final rules = isPreSale
        ? '进入语音室表示同意生成本单相关的 AI 摘要；售前沟通不会自动生成订单。'
        : '订单语音仅用于当前履约。可最小化保持通话，退出后回到订单页面可再次手动进入。';

    final children = <Widget>[];
    if (failed) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('retry-order-voice'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('重新连接语音'),
            ),
          ),
        ),
      );
    }
    for (final message in [...liveMessages, ...localMessages]) {
      final senderLabel = message.system
          ? '系统'
          : message.mine
          ? '我'
          : message.senderName;
      if (message.messageType == 4 ||
          message.messageType == 9 ||
          message.messageType == 5 ||
          message.messageType == 6) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  senderLabel,
                  style: TextStyle(
                    color: message.mine
                        ? OriginColors.infoDeep
                        : _RoomTone.nameGold,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                ChatMessageContent(
                  message: message,
                  apiBaseUrl: apiBaseUrl,
                  favoritedStickerIds: favoritedStickerIds,
                  favoriteBusyMessageId: favoriteBusyMessageId,
                  onFavoriteSticker: onFavoriteSticker,
                  onCancelUpload: onCancelUpload,
                  onRetryMessage: onRetryMessage,
                ),
              ],
            ),
          ),
        );
      } else {
        children.add(
          _UserChatLine(
            name: senderLabel,
            mine: message.mine,
            text: message.displayContent,
          ),
        );
      }
    }
    if (companionJoined) {
      children.add(
        _JoinLine(name: companionName, channel: isPreSale ? '售前' : '订单'),
      );
    }
    children.add(_StatusLine(text: statusLine));
    children.add(
      _GlassNotice(
        text: voiceOnline
            ? microphoneMuted
                  ? '麦克风已关闭'
                  : '麦克风已开启'
            : '语音未连接',
      ),
    );
    children.add(_GlassNotice(text: rules, large: true));

    return ListView(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      children: children.reversed.toList(),
    );
  }
}

class _GlassNotice extends StatelessWidget {
  const _GlassNotice({required this.text, this.large = false});

  final String text;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _RoomTone.glass,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: large ? 12 : 9,
          ),
          child: Text(
            text,
            style: TextStyle(
              color: _RoomTone.chat,
              fontSize: large ? 13 : 12,
              height: 1.45,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _RoomTone.glass,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Text(
            text,
            style: const TextStyle(
              color: _RoomTone.chat,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
      ),
    );
  }
}

class _JoinLine extends StatelessWidget {
  const _JoinLine({required this.name, required this.channel});

  final String name;
  final String channel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: name,
              style: const TextStyle(
                color: _RoomTone.nameGold,
                fontWeight: FontWeight.w800,
              ),
            ),
            const TextSpan(text: ' 通过 '),
            TextSpan(
              text: channel,
              style: const TextStyle(
                color: OriginColors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const TextSpan(text: ' 来了'),
          ],
        ),
        style: const TextStyle(color: OriginColors.secondary, fontSize: 13),
      ),
    );
  }
}

class _UserChatLine extends StatelessWidget {
  const _UserChatLine({
    required this.name,
    required this.mine,
    required this.text,
  });

  final String name;
  final bool mine;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$name  ',
              style: TextStyle(
                color: mine ? OriginColors.infoDeep : _RoomTone.nameGold,
                fontWeight: FontWeight.w800,
              ),
            ),
            TextSpan(text: text),
          ],
        ),
        style: const TextStyle(
          color: OriginColors.text,
          fontSize: 13,
          height: 1.4,
        ),
      ),
    );
  }
}

class _BookBar extends StatelessWidget {
  const _BookBar({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: SizedBox(
        width: double.infinity,
        height: 44,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: _RoomTone.gold,
            foregroundColor: _RoomTone.goldText,
            shape: const StadiumBorder(),
          ),
          child: const Text('指定并下单'),
        ),
      ),
    );
  }
}

class _CircleBtn extends StatelessWidget {
  const _CircleBtn({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.active = false,
    this.danger = false,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final bool active;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final bg = danger
        ? OriginColors.dangerSoft
        : active
        ? OriginColors.signal
        : OriginColors.surface;
    final fg = danger
        ? OriginColors.danger
        : active
        ? OriginColors.ink
        : OriginColors.text;
    final borderColor = danger
        ? OriginColors.dangerBorder
        : active
        ? OriginColors.limeBorder
        : OriginColors.border;
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: bg,
        shape: CircleBorder(side: BorderSide(color: borderColor)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, color: fg, size: 18),
          ),
        ),
      ),
    );
  }
}
