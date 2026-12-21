import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../core/voice_room_models.dart';
import 'twitch_discovery_ui.dart';

class VoiceRoomMiniBar extends StatefulWidget {
  const VoiceRoomMiniBar({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  State<VoiceRoomMiniBar> createState() => _VoiceRoomMiniBarState();
}

class _VoiceRoomMiniBarState extends State<VoiceRoomMiniBar> {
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
    final state = ClubScope.of(context);
    final session = state.activeVoiceRoom;
    if (session == null || !state.hasMinimizedVoiceRoom) {
      return const SizedBox.shrink();
    }
    final accent = Theme.of(context).colorScheme.primary;
    final elapsed = DateTime.now().difference(session.startedAt);
    final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
    final activeCall = session.kind == VoiceRoomKind.chat
        ? state.chatCallForRoom(session.roomId)
        : null;
    final statusSubtitle = session.kind == VoiceRoomKind.chat
        ? (session.companionJoined
              ? '双方语音中 · 点击返回聊天'
              : activeCall?.isRinging == true
              ? '正在呼叫对方 · 点击返回聊天'
              : session.supportChat
              ? '客服语音已开启 · 点击返回聊天'
              : '语音已开启 · 点击返回聊天')
        : (session.companionJoined ? '双方语音中 · 点击展开' : '等待陪玩加入 · 点击展开');
    return Material(
      color: TwitchDiscoveryColors.cardBg,
      child: InkWell(
        key: const Key('voice-room-mini-bar'),
        onTap: widget.onOpen,
        child: Container(
          height: 64,
          padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color.alphaBlend(
                  accent.withValues(alpha: .08),
                  OriginColors.surface,
                ),
                OriginColors.surface,
              ],
            ),
            border: Border(
              top: BorderSide(color: accent.withValues(alpha: .35)),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: accent.withValues(alpha: .5)),
                ),
                child: Icon(
                  state.voiceMicrophoneMuted
                      ? Icons.mic_off_rounded
                      : Icons.graphic_eq_rounded,
                  color: accent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.kind == VoiceRoomKind.chat
                          ? session.title
                          : '${session.title} · ${session.companionName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OriginColors.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      statusSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: TwitchDiscoveryColors.pillBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: TwitchDiscoveryColors.pillBorder),
                ),
                child: Text(
                  '$minutes:$seconds',
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 56,
                height: 38,
                child: OutlinedButton(
                  key: const Key('voice-mini-end'),
                  onPressed: state.endVoiceRoom,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 38),
                    padding: EdgeInsets.zero,
                    foregroundColor: OriginColors.danger,
                    backgroundColor: OriginColors.danger.withValues(alpha: .08),
                    side: BorderSide(
                      color: OriginColors.danger.withValues(alpha: .65),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    '结束',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
