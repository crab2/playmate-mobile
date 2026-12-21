import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../core/voice_room_models.dart';
import '../widgets/discovery_interactions.dart';
import '../widgets/incoming_call_overlay.dart';
import '../widgets/origin_ui.dart';
import '../widgets/voice_room_floating_bubble.dart';
import '../widgets/voice_room_mini_bar.dart';
import 'companion_fulfillment_screen.dart';
import 'companion_grab_screen.dart';
import 'companion_income_screen.dart';
import 'companion_profile_screen.dart';
import 'room_text_chat_screen.dart';
import 'voice_room_screen.dart';

class CompanionWorkspaceShell extends StatefulWidget {
  const CompanionWorkspaceShell({super.key});

  @override
  State<CompanionWorkspaceShell> createState() =>
      _CompanionWorkspaceShellState();
}

class _CompanionWorkspaceShellState extends State<CompanionWorkspaceShell> {
  int _index = 3;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final profile = CompanionProfileScreen(onSwitchTab: _select);

    return Theme(
      data: OriginTheme.companion(),
      child: AppFrame(
        child: Scaffold(
          body: Stack(
            children: [
              state.isLive
                  ? profile
                  : IndexedStack(
                      index: _index,
                      children: [
                        CompanionGrabScreen(onSwitchTab: _select),
                        CompanionFulfillmentScreen(onSwitchTab: _select),
                        const CompanionIncomeScreen(),
                        profile,
                      ],
                    ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IncomingCallBanner(
                  onAcceptedOpenRoom: (ctx, call, room) => openChatVoiceRoom(
                    ctx,
                    state,
                    roomId: room.id,
                    support: call.supportCall || room.isSupportRoom,
                  ),
                ),
              ),
              if (!VoiceRoomFloatingOverlay.hasHost(context) &&
                  state.hasMinimizedVoiceBubble)
                VoiceRoomFloatingBubbleLayer(
                  onOpen: () => _openVoiceRoom(state),
                ),
            ],
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (state.hasMinimizedChatVoice)
                VoiceRoomMiniBar(onOpen: () => _openVoiceRoom(state)),
              if (!state.isLive)
                _CompanionNavigationBar(index: _index, onSelect: _select),
            ],
          ),
        ),
      ),
    );
  }

  void _select(int index) => setState(() => _index = index);

  void _openVoiceRoom(ClubState state) {
    final session = state.activeVoiceRoom;
    state.expandVoiceRoom();
    if (session?.kind == VoiceRoomKind.chat) {
      openChatVoiceRoom(
        context,
        state,
        roomId: session!.roomId,
        support: session.supportChat,
        companion: state.activeChatVoiceCompanion,
      );
      return;
    }
    pushScreen(context, const VoiceRoomScreen());
  }
}

class _CompanionNavigationBar extends StatelessWidget {
  const _CompanionNavigationBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  static const items = [
    (Icons.bolt_rounded, '抢单'),
    (Icons.assignment_rounded, '履约'),
    (Icons.payments_rounded, '收入'),
    (Icons.badge_rounded, '我的'),
  ];

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFAFFFFFF),
        border: Border(top: BorderSide(color: OriginColors.border)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: List.generate(items.length, (itemIndex) {
              final active = itemIndex == index;
              return Expanded(
                child: TactilePressScale(
                  pressedScale: 0.91,
                  hapticOnPress: true,
                  child: InkResponse(
                    key: Key('companion-tab-$itemIndex'),
                    onTap: () => onSelect(itemIndex),
                    radius: 30,
                    child: Semantics(
                      selected: active,
                      label: items[itemIndex].$2,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            width: active ? 52 : 44,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: active
                                  ? const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        CompanionColors.accentLight,
                                        CompanionColors.accent,
                                      ],
                                    )
                                  : null,
                              color: active ? null : Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: active
                                  ? [
                                      BoxShadow(
                                        color: accent.withValues(alpha: 0.24),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Icon(
                              items[itemIndex].$1,
                              size: 21,
                              color: active ? Colors.white : OriginColors.muted,
                            ),
                          ),
                          const SizedBox(height: 3.5),
                          Text(
                            items[itemIndex].$2,
                            style: TextStyle(
                              color: active
                                  ? CompanionColors.accentDeep
                                  : OriginColors.muted,
                              fontSize: 11,
                              fontWeight: active
                                  ? FontWeight.w900
                                  : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
