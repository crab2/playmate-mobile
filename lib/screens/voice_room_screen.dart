import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/mock_data.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/voice_room_models.dart';
import '../features/orders/room_models.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'service_detail_screen.dart';

abstract final class _RoomTone {
  static const bgTop = Color(0xFF1E1438);
  static const bgMid = Color(0xFF101522);
  static const bgBottom = OriginColors.bgDeep;
  static const glass = TwitchDiscoveryColors.cardGlass;
  static const glassStrong = TwitchDiscoveryColors.pillBg;
  static const chip = TwitchDiscoveryColors.pillBg;
  static const gold = OriginColors.signal;
  static const goldText = OriginColors.bgDeep;
  static const online = TwitchDiscoveryColors.supportMint;
  static const chat = Color(0xFFD6E4F0);
  static const muted = OriginColors.secondary;
  static const nameGold = Color(0xFFE9C781);
}

class VoiceRoomScreen extends StatefulWidget {
  const VoiceRoomScreen({super.key});

  @override
  State<VoiceRoomScreen> createState() => _VoiceRoomScreenState();
}

class _VoiceRoomScreenState extends State<VoiceRoomScreen> {
  final _messageController = TextEditingController();
  final List<String> _messages = [];
  Timer? _ticker;
  String? _selectedCompanionId;
  bool _handledPop = false;
  bool _confirmStartOpen = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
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
    final statusLine = _statusLine(state, session, isPreSale, liveRoom);
    final pendingStartOrder = state.pendingVoiceRoomStartOrder;

    return PopScope<void>(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop || _handledPop) return;
        _handledPop = true;
        if (isPreSale) {
          state.minimizeVoiceRoom();
        } else {
          state.endVoiceRoom();
        }
      },
      child: AppFrame(
        child: Scaffold(
          backgroundColor: _RoomTone.bgBottom,
          resizeToAvoidBottomInset: true,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const _RoomBackdrop(),
              SafeArea(
                child: Column(
                  children: [
                    _RoomHeader(
                      session: session,
                      isPreSale: isPreSale,
                      gameLabel: _gameLabel(state, session),
                      timer: _formatElapsed(session.startedAt),
                      onClose: isPreSale ? _minimize : _endRoom,
                      onEnd: _endRoom,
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
                    const SizedBox(height: 8),
                    Expanded(
                      child: _ChatPane(
                        isPreSale: isPreSale,
                        statusLine: statusLine,
                        companionName: session.companionName,
                        companionJoined: session.companionJoined,
                        liveMessages: liveRoom ? state.roomMessages : const [],
                        localMessages: liveRoom ? const [] : _messages,
                        failed: liveRoom && state.voicePhase == 'failed',
                        voiceOnline: state.isVoiceOnline,
                        microphoneMuted: state.voiceMicrophoneMuted,
                        onRetry: state.retryOrderVoice,
                      ),
                    ),
                    if (isPreSale)
                      _BookBar(onPressed: () => _selectAndBook(session)),
                    if (pendingStartOrder != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                        child: Tooltip(
                          message: state.canConfirmVoiceRoomStart
                              ? '确认开始服务'
                              : '服务端尚未开放玩家确认动作',
                          child: SizedBox(
                            width: double.infinity,
                            height: 44,
                            child: FilledButton.icon(
                              key: const Key('confirm-start-service-button'),
                              onPressed:
                                  state.canConfirmVoiceRoomStart &&
                                      !state.orderBusy &&
                                      !_confirmStartOpen
                                  ? () =>
                                        _confirmStart(state, pendingStartOrder)
                                  : null,
                              style: FilledButton.styleFrom(
                                backgroundColor: _RoomTone.gold,
                                foregroundColor: _RoomTone.goldText,
                                disabledBackgroundColor: _RoomTone.glassStrong,
                                disabledForegroundColor: _RoomTone.muted,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              icon: const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 20,
                              ),
                              label: const Text('确认开始服务'),
                            ),
                          ),
                        ),
                      ),
                    _Composer(
                      controller: _messageController,
                      muted: state.voiceMicrophoneMuted || !state.isVoiceOnline,
                      voiceOnline: state.isVoiceOnline,
                      speakerOn: state.voiceSpeakerEnabled,
                      onSend: _sendMessage,
                      onMute: _toggleMicrophone,
                      onSpeaker: state.toggleVoiceSpeaker,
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
    for (final item in state.companions) {
      if (item.id == session.companionId && item.games.isNotEmpty) {
        return item.games.first;
      }
    }
    final appointment = session.appointmentLabel;
    if (appointment != null && appointment.isNotEmpty) return appointment;
    return '电竞陪玩';
  }

  String _formatElapsed(DateTime startedAt) {
    final elapsed = DateTime.now().difference(startedAt);
    final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _toggleMicrophone() async {
    try {
      await ClubScope.of(context).toggleVoiceMicrophone();
    } catch (_) {
      if (mounted) showOriginMessage(context, '麦克风切换失败，请重试');
    }
  }

  Future<void> _confirmStart(ClubState state, ClubOrder order) async {
    if (_confirmStartOpen || state.orderBusy) return;
    setState(() => _confirmStartOpen = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _ConfirmStartDialog(state: state, order: order),
      );
      if (confirmed == true && mounted) {
        showOriginMessage(context, '已确认开始服务，订单正式进入履约中');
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
    setState(() => _messages.add(message));
  }

  void _minimize() {
    final state = ClubScope.of(context);
    if (!state.minimizeVoiceRoom()) return;
    _handledPop = true;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _endRoom() {
    _handledPop = true;
    ClubScope.of(context).endVoiceRoom();
    Navigator.pop(context);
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
                    ? '售前语音仅用于确认沟通方式与服务意向，双方都可收起房间继续浏览。'
                    : '订单语音用于当前履约。离开即退出房间并返回订单页面，不能收起为后台通话。',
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
                          selectedColor: TwitchDiscoveryColors.violet,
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

class _RoomBackdrop extends StatelessWidget {
  const _RoomBackdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_RoomTone.bgTop, _RoomTone.bgMid, _RoomTone.bgBottom],
          stops: [0, 0.42, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -80,
            right: -40,
            width: 260,
            height: 260,
            child: Opacity(
              opacity: 0.45,
              child: Image.asset(
                'assets/decor/blob-magenta.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
          Positioned(
            bottom: 120,
            left: -60,
            width: 220,
            height: 220,
            child: Opacity(
              opacity: 0.22,
              child: Image.asset(
                'assets/decor/blob-cyan.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0.18,
              child: Image.asset(
                'assets/decor/smoke-soft.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
        ],
      ),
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
  final String timer;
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
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _TimerPill(timer: timer),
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
                  color: Colors.white,
                ),
              ),
              IconButton(
                key: Key(isPreSale ? 'minimize-voice-room' : 'exit-voice-room'),
                tooltip: isPreSale ? '收起语音房' : '退出语音房',
                onPressed: onClose,
                icon: Icon(
                  isPreSale
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.close_rounded,
                  color: Colors.white,
                ),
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

class _TimerPill extends StatelessWidget {
  const _TimerPill({required this.timer});

  final String timer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _RoomTone.gold,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        timer,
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
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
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
                      border: Border.all(
                        color: OriginColors.bgDeep,
                        width: 2,
                      ),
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
              color: Colors.white,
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
    required this.failed,
    required this.voiceOnline,
    required this.microphoneMuted,
    required this.onRetry,
  });

  final bool isPreSale;
  final String statusLine;
  final String companionName;
  final bool companionJoined;
  final List<dynamic> liveMessages;
  final List<String> localMessages;
  final bool failed;
  final bool voiceOnline;
  final bool microphoneMuted;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final rules = isPreSale
        ? '进入语音室表示同意生成本单相关的 AI 摘要；售前沟通不会自动生成订单。'
        : '订单语音仅用于当前履约。退出后回到订单页面，可再次手动进入。';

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
    for (final message in liveMessages) {
      children.add(
        _UserChatLine(
          name: message.system
              ? '系统'
              : message.mine
              ? '我'
              : message.senderName,
          mine: message.mine as bool,
          text: message.content as String,
        ),
      );
    }
    for (final message in localMessages) {
      children.add(_UserChatLine(name: '我', mine: true, text: message));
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
              style: const TextStyle(color: _RoomTone.gold),
            ),
            const TextSpan(text: ' 来了'),
          ],
        ),
        style: const TextStyle(color: Colors.white70, fontSize: 13),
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
                color: mine ? const Color(0xFF7EE7FF) : _RoomTone.nameGold,
                fontWeight: FontWeight.w800,
              ),
            ),
            TextSpan(text: text),
          ],
        ),
        style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
      ),
    );
  }
}

class _ConfirmStartDialog extends StatefulWidget {
  const _ConfirmStartDialog({required this.state, required this.order});

  final ClubState state;
  final ClubOrder order;

  @override
  State<_ConfirmStartDialog> createState() => _ConfirmStartDialogState();
}

class _ConfirmStartDialogState extends State<_ConfirmStartDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_busy || widget.state.orderBusy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.confirmOrderStart(widget.order);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiError ? error.message : '确认开始服务失败，请重试',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final canSubmit =
            widget.state.canConfirmVoiceRoomStart &&
            widget.state.pendingVoiceRoomStartOrder?.id == widget.order.id;
        return PopScope(
          canPop: !_busy,
          child: AlertDialog(
            backgroundColor: const Color(0xFF1A1038),
            title: const Text('确认开始服务？'),
            content: _error != null || (!canSubmit && !_busy)
                ? Text(
                    _error ?? '开始服务申请已变化，请返回房间查看最新状态',
                    style: const TextStyle(color: _RoomTone.muted),
                  )
                : null,
            actions: [
              TextButton(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
              FilledButton.icon(
                key: const Key('submit-start-service-button'),
                onPressed: _busy || widget.state.orderBusy || !canSubmit
                    ? null
                    : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: _RoomTone.gold,
                  foregroundColor: _RoomTone.goldText,
                ),
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: Text(_busy ? '正在确认…' : '开始服务'),
              ),
            ],
          ),
        );
      },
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

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.muted,
    required this.voiceOnline,
    required this.speakerOn,
    required this.onSend,
    required this.onMute,
    required this.onSpeaker,
  });

  final TextEditingController controller;
  final bool muted;
  final bool voiceOnline;
  final bool speakerOn;
  final VoidCallback onSend;
  final VoidCallback onMute;
  final VoidCallback onSpeaker;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('voice-message-field'),
              controller: controller,
              minLines: 1,
              maxLines: 1,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: '说点什么...',
                hintStyle: const TextStyle(
                  color: _RoomTone.muted,
                  fontSize: 14,
                ),
                filled: true,
                fillColor: _RoomTone.glassStrong,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _CircleBtn(
            key: const Key('voice-send-button'),
            icon: Icons.send_rounded,
            tooltip: '发送',
            onPressed: onSend,
          ),
          const SizedBox(width: 8),
          _CircleBtn(
            icon: speakerOn
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded,
            tooltip: speakerOn ? '扬声器' : '听筒',
            active: speakerOn,
            onPressed: onSpeaker,
          ),
          const SizedBox(width: 8),
          _CircleBtn(
            key: const Key('voice-mute-button'),
            icon: muted ? Icons.mic_off_rounded : Icons.mic_rounded,
            tooltip: !voiceOnline
                ? '开启语音'
                : muted
                ? '开启麦克风'
                : '关闭麦克风',
            danger: muted,
            onPressed: onMute,
          ),
        ],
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
        ? const Color(0xFF5A1D32)
        : active
        ? const Color(0xFF3A2A68)
        : const Color(0xFF221544);
    final fg = danger
        ? OriginColors.danger
        : active
        ? _RoomTone.gold
        : Colors.white;
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: fg, size: 20),
          ),
        ),
      ),
    );
  }
}
