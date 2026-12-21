import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/orders/room_models.dart';
import '../features/orders/voice_call_state.dart';
import 'twitch_discovery_ui.dart';

class ChatVoiceBar extends StatelessWidget {
  const ChatVoiceBar({
    super.key,
    required this.state,
    required this.room,
    required this.canInitiateCall,
    required this.onStartVoice,
    required this.onAcceptIncoming,
    required this.onRejectIncoming,
  });

  final ClubState state;
  final OrderRoomSnapshot room;
  final bool canInitiateCall;
  final VoidCallback onStartVoice;
  final Future<void> Function(VoiceCall call) onAcceptIncoming;
  final Future<void> Function(VoiceCall call) onRejectIncoming;

  @override
  Widget build(BuildContext context) {
    final incoming = state.incomingCallForRoom(room.id);
    if (incoming != null && incoming.isRinging) {
      return _IncomingRoomCallCard(
        call: incoming,
        onAccept: () => onAcceptIncoming(incoming),
        onReject: () => onRejectIncoming(incoming),
      );
    }

    final isActiveHere = state.isChatVoiceRoom(room.id);
    final call = state.chatCallForRoom(room.id);
    final notice = state.chatVoiceNotices[room.id];
    final busy = state.chatBusyByRoom[room.id] == true;

    if (isActiveHere) {
      return ListenableBuilder(
        listenable: state.speakers,
        builder: (_, _) => _ActiveRoomVoiceCard(
          state: state,
          room: room,
          call: call,
        ),
      );
    }

    if (busy ||
        (notice != null && notice.isNotEmpty) ||
        (call != null && call.isTerminal)) {
      final me = state.currentUser?.id ?? '';
      final text = busy
          ? '对方正在通话中，请稍后再试'
          : (notice != null && notice.isNotEmpty)
          ? notice
          : call!.statusMessage(outgoing: call.isOutgoingFrom(me));
      return _VoiceNoticeCard(
        message: text,
        canRetry: canInitiateCall,
        onRetry: onStartVoice,
        onDismiss: () => state.clearChatVoiceNotice(room.id),
      );
    }

    return const SizedBox.shrink();
  }
}

class _IncomingRoomCallCard extends StatefulWidget {
  const _IncomingRoomCallCard({
    required this.call,
    required this.onAccept,
    required this.onReject,
  });

  final VoiceCall call;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  State<_IncomingRoomCallCard> createState() => _IncomingRoomCallCardState();
}

class _IncomingRoomCallCardState extends State<_IncomingRoomCallCard> {
  Timer? _ticker;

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = widget.call.remainingSecondsAt();
    final countdown = remaining > 0 ? ' · ${remaining}s' : '';
    return _VoiceBarContainer(
      borderColor: TwitchDiscoveryColors.supportMint.withValues(alpha: .72),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.ring_volume_rounded,
                color: TwitchDiscoveryColors.supportMint,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${widget.call.callerDisplayName} 邀请语音通话$countdown',
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('chat-voice-reject-button'),
                  onPressed: widget.onReject,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    foregroundColor: OriginColors.danger,
                    backgroundColor: OriginColors.danger.withValues(alpha: .08),
                    side: BorderSide(
                      color: OriginColors.danger.withValues(alpha: .6),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: const Text('拒绝'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('chat-voice-accept-button'),
                  onPressed: widget.onAccept,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    backgroundColor: TwitchDiscoveryColors.supportMint,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  icon: const Icon(Icons.call_rounded, size: 16),
                  label: const Text('接听'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActiveRoomVoiceCard extends StatefulWidget {
  const _ActiveRoomVoiceCard({
    required this.state,
    required this.room,
    required this.call,
  });

  final ClubState state;
  final OrderRoomSnapshot room;
  final VoiceCall? call;

  @override
  State<_ActiveRoomVoiceCard> createState() => _ActiveRoomVoiceCardState();
}

class _ActiveRoomVoiceCardState extends State<_ActiveRoomVoiceCard> {
  Timer? _ringTicker;

  @override
  void dispose() {
    _ringTicker?.cancel();
    super.dispose();
  }

  void _syncRingTicker(bool ringing) {
    if (ringing) {
      _ringTicker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _ringTicker?.cancel();
      _ringTicker = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final room = widget.room;
    final call = widget.call;
    final me = state.currentUser?.id ?? '';
    final syncedRoom = state.chatVoiceRooms[room.id] ?? room;
    final counterpart = pickCounterpartMember(
      syncedRoom,
      me,
      preferSupport: syncedRoom.isSupportRoom,
    );
    final peerOnline = hasOtherVoiceOnlineMember(syncedRoom, me);
    final isRinging = call != null && call.isRinging && !peerOnline;
    _syncRingTicker(isRinging);
    final phase = state.voicePhase;
    final localSpeaking = state.isSpeakingRtcUser(state.localRtcUserId);
    final peerSpeaking = state.isSpeakingRtcUser(counterpart?.rtcUserId) ||
        state.remoteRtcUserIds.any(state.isSpeakingRtcUser);

    if (phase == 'connecting') {
      return _VoiceBarContainer(
        child: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                '正在连接实时语音...',
                style: TextStyle(color: OriginColors.text, fontSize: 13),
              ),
            ),
            TextButton(
              onPressed: () => state.endChatVoice(),
              child: const Text('取消'),
            ),
          ],
        ),
      );
    }

    if (phase == 'failed') {
      return _VoiceBarContainer(
        borderColor: OriginColors.danger.withValues(alpha: .6),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: OriginColors.danger, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                state.voiceStatusLabel.isEmpty
                    ? '语音连接失败，可继续文字沟通'
                    : state.voiceStatusLabel,
                style: const TextStyle(color: OriginColors.text, fontSize: 12),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              key: const Key('chat-voice-retry-button'),
              onPressed: () => state.retryOrderVoice(),
              child: const Text('重试'),
            ),
            TextButton(
              onPressed: () => state.endChatVoice(),
              child: const Text('关闭'),
            ),
          ],
        ),
      );
    }

    final remaining = call?.remainingSecondsAt() ?? 0;
    final statusText = isRinging
        ? (remaining > 0 ? '正在呼叫对方（${remaining}s）' : '正在呼叫对方...')
        : peerOnline
        ? (peerSpeaking ? '对方正在说话' : '对方已在语音中')
        : '语音已连接，等待对方加入';

    return _VoiceBarContainer(
      borderColor: isRinging
          ? OriginColors.warning.withValues(alpha: .6)
          : OriginColors.info.withValues(alpha: .55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isRinging
                    ? Icons.phone_forwarded_rounded
                    : Icons.graphic_eq_rounded,
                size: 17,
                color: isRinging ? OriginColors.warning : OriginColors.info,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusText,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (localSpeaking && !state.voiceMicrophoneMuted) ...[
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: OriginColors.success.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    '收音中',
                    style: TextStyle(
                      color: OriginColors.success,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              if (!isRinging && state.voiceConnectedAt != null)
                _VoiceElapsedLabel(startedAt: state.voiceConnectedAt!),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _VoiceControlChip(
                buttonKey: const Key('chat-voice-mute-button'),
                icon: state.voiceMicrophoneMuted
                    ? Icons.mic_off_rounded
                    : Icons.mic_rounded,
                label: state.voiceMicrophoneMuted ? '已静音' : '麦克风',
                active: !state.voiceMicrophoneMuted,
                activeColor: OriginColors.accent,
                onTap: () => state.toggleVoiceMicrophone(),
              ),
              _VoiceControlChip(
                buttonKey: const Key('chat-voice-speaker-button'),
                icon: state.voiceSpeakerEnabled
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                label: state.voiceSpeakerEnabled ? '声音开' : '声音关',
                active: state.voiceSpeakerEnabled,
                activeColor: OriginColors.info,
                onTap: state.toggleVoiceSpeaker,
              ),
              _VoiceControlChip(
                buttonKey: Key(
                  isRinging
                      ? 'chat-voice-cancel-button'
                      : 'chat-voice-hangup-button',
                ),
                icon: Icons.call_end_rounded,
                label: isRinging ? '取消呼叫' : '挂断语音',
                active: true,
                activeColor: OriginColors.danger,
                onTap: () => isRinging
                    ? state.cancelChatCall(room.id)
                    : state.endChatVoice(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VoiceNoticeCard extends StatelessWidget {
  const _VoiceNoticeCard({
    required this.message,
    required this.canRetry,
    required this.onRetry,
    required this.onDismiss,
  });

  final String message;
  final bool canRetry;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return _VoiceBarContainer(
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 17,
            color: OriginColors.secondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 12,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (canRetry)
            TextButton(
              key: const Key('chat-voice-recall-button'),
              onPressed: onRetry,
              child: const Text('重新呼叫'),
            ),
          IconButton(
            tooltip: '关闭提示',
            onPressed: onDismiss,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _VoiceBarContainer extends StatelessWidget {
  const _VoiceBarContainer({
    required this.child,
    this.borderColor,
  });

  final Widget child;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: TwitchDiscoveryColors.cardGlass,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor ?? TwitchDiscoveryColors.pillBorder,
        ),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _VoiceControlChip extends StatelessWidget {
  const _VoiceControlChip({
    this.buttonKey,
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  final Key? buttonKey;
  final IconData icon;
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? activeColor : OriginColors.muted;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: color.withValues(alpha: .48)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoiceElapsedLabel extends StatefulWidget {
  const _VoiceElapsedLabel({required this.startedAt});

  final DateTime startedAt;

  @override
  State<_VoiceElapsedLabel> createState() => _VoiceElapsedLabelState();
}

class _VoiceElapsedLabelState extends State<_VoiceElapsedLabel> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = DateTime.now().difference(widget.startedAt);
    final total = elapsed.inSeconds < 0 ? 0 : elapsed.inSeconds;
    final mins = (total ~/ 60).toString().padLeft(2, '0');
    final secs = (total % 60).toString().padLeft(2, '0');
    return Text(
      '$mins:$secs',
      style: const TextStyle(
        color: OriginColors.info,
        fontSize: 12,
        fontWeight: FontWeight.w800,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }
}
