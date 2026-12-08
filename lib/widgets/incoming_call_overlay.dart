import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/orders/room_models.dart';
import '../features/orders/voice_call_state.dart';
import 'origin_ui.dart';
import 'twitch_discovery_ui.dart';

class IncomingCallBanner extends StatefulWidget {
  const IncomingCallBanner({
    super.key,
    required this.onAcceptedOpenRoom,
  });

  final void Function(BuildContext context, VoiceCall call, OrderRoomSnapshot room)
  onAcceptedOpenRoom;

  @override
  State<IncomingCallBanner> createState() => _IncomingCallBannerState();
}

class _IncomingCallBannerState extends State<IncomingCallBanner> {
  bool _busy = false;
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker(bool active) {
    if (active) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> _accept(ClubState state, VoiceCall call) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final room = await state.acceptIncomingVoiceCall(call);
      if (!mounted || room == null) return;
      widget.onAcceptedOpenRoom(context, call, room);
    } on ApiError catch (error) {
      if (mounted) showOriginMessage(context, error.message);
    } catch (_) {
      if (mounted) showOriginMessage(context, '接听语音失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject(ClubState state, VoiceCall call) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await state.rejectIncomingVoiceCall(call);
    } on ApiError catch (error) {
      if (mounted) showOriginMessage(context, error.message);
    } catch (_) {
      if (mounted) showOriginMessage(context, '拒接失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final call = state.topIncomingVoiceCall;
    final ringing = call != null && call.isRinging;
    _syncTicker(ringing);
    if (!ringing) {
      return const SizedBox.shrink();
    }

    final remaining = call.remainingSecondsAt();
    final kindLabel = call.supportCall ? '客服语音邀请' : '私聊语音邀请';
    final timerLabel = remaining > 0 ? ' · ${remaining}s' : '';

    return SafeArea(
      bottom: false,
      child: Container(
        key: const Key('global-incoming-call-banner'),
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: TwitchDiscoveryColors.cardGlass,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: TwitchDiscoveryColors.supportMint.withValues(alpha: .78),
          ),
          boxShadow: [
            const BoxShadow(
              color: Color(0x80000000),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
            BoxShadow(
              color: TwitchDiscoveryColors.supportMint.withValues(alpha: .16),
              blurRadius: 18,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.supportMint.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: TwitchDiscoveryColors.supportMint.withValues(alpha: .5),
                ),
              ),
              child: const Icon(
                Icons.ring_volume_rounded,
                color: TwitchDiscoveryColors.supportMint,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    call.callerDisplayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$kindLabel$timerLabel',
                    style: const TextStyle(
                      color: TwitchDiscoveryColors.supportMint,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            OutlinedButton(
              key: const Key('global-incoming-reject'),
              onPressed: _busy ? null : () => _reject(state, call),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(54, 40),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                foregroundColor: OriginColors.danger,
                backgroundColor: OriginColors.danger.withValues(alpha: .08),
                side: BorderSide(
                  color: OriginColors.danger.withValues(alpha: .6),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              child: const Text(
                '拒绝',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 6),
            FilledButton(
              key: const Key('global-incoming-accept'),
              onPressed: _busy ? null : () => _accept(state, call),
              style: FilledButton.styleFrom(
                minimumSize: const Size(58, 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                backgroundColor: TwitchDiscoveryColors.supportMint,
                foregroundColor: OriginColors.bgDeep,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              child: _busy
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: OriginColors.bgDeep,
                      ),
                    )
                  : const Text(
                      '接听',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
