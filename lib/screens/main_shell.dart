import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/companion_workspace_models.dart';
import '../core/theme.dart';
import '../core/voice_room_models.dart';
import '../widgets/incoming_call_overlay.dart';
import '../widgets/origin_ui.dart';
import '../widgets/voice_room_floating_bubble.dart';
import '../widgets/voice_room_mini_bar.dart';
import 'companion_workspace_shell.dart';
import 'find_playmate_screen.dart';
import 'home_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';
import 'room_text_chat_screen.dart';
import 'voice_room_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  PlayerTab _tab = PlayerTab.home;
  FindMethod _method = FindMethod.services;
  List<String> _serviceTags = const [];
  int _catalogEntry = 0;
  final _visited = {PlayerTab.home};

  void _select(PlayerTab tab) {
    setState(() {
      _tab = tab;
      _visited.add(tab);
    });
  }

  void _find(FindMethod method) {
    setState(() {
      _method = method;
      _tab = PlayerTab.find;
      _visited.add(_tab);
    });
  }

  Widget _page(PlayerTab tab) => switch (tab) {
    PlayerTab.home => HomeScreen(
      isActive: _tab == PlayerTab.home,
      onFind: (method) {
        if (method == FindMethod.services) {
          _serviceTags = [];
          _catalogEntry++;
        }
        _find(method);
      },
      onServiceTags: (tags) {
        _serviceTags = tags;
        _catalogEntry++;
        _find(FindMethod.services);
      },
    ),
    PlayerTab.find => FindPlaymateScreen(
      isActive: _tab == PlayerTab.find,
      method: _method,
      onSelect: _find,
      serviceTags: _serviceTags,
      catalogEntry: _catalogEntry,
    ),
    PlayerTab.orders => OrdersScreen(isActive: _tab == PlayerTab.orders),
    PlayerTab.profile => ProfileScreen(
      isActive: _tab == PlayerTab.profile,
      onOrders: () => _select(PlayerTab.orders),
      onSupport: () => _find(FindMethod.support),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    if (state.workspace == UserWorkspace.companion) {
      return const CompanionWorkspaceShell();
    }
    final pages = [
      for (final tab in PlayerTab.values)
        _visited.contains(tab) ? _page(tab) : const SizedBox.shrink(),
    ];
    return AppFrame(
      child: Scaffold(
        body: Stack(
          children: [
            IndexedStack(index: _tab.index, children: pages),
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
            _ClubNavigationBar(tab: _tab, onSelect: _select),
          ],
        ),
      ),
    );
  }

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

enum PlayerTab {
  home(Icons.home_rounded, '首页'),
  find(Icons.sports_esports_rounded, '找陪玩'),
  orders(Icons.receipt_long_rounded, '订单'),
  profile(Icons.person_rounded, '我的');

  const PlayerTab(this.icon, this.label);
  final IconData icon;
  final String label;
}

class _ClubNavigationBar extends StatelessWidget {
  const _ClubNavigationBar({required this.tab, required this.onSelect});
  final PlayerTab tab;
  final ValueChanged<PlayerTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xF5070C13),
        border: Border(top: BorderSide(color: OriginColors.border)),
        boxShadow: [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 28,
            offset: Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
          child: Row(
            children: List.generate(PlayerTab.values.length, (itemIndex) {
              final item = PlayerTab.values[itemIndex];
              final active = item == tab;
              return Expanded(
                child: InkResponse(
                  key: Key('tab-${item.name}'),
                  onTap: () => onSelect(item),
                  radius: 28,
                  child: Semantics(
                    selected: active,
                    label: item.label,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 36,
                          height: 32,
                          decoration: BoxDecoration(
                            color: active
                                ? const Color(0xFFD9FF55)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            item.icon,
                            size: 21,
                            color: active
                                ? OriginColors.bgDeep
                                : OriginColors.muted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          style: TextStyle(
                            color: active
                                ? OriginColors.signal
                                : OriginColors.muted,
                            fontSize: 11,
                            fontWeight: active
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ],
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
