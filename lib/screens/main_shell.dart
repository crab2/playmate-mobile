import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/companion_workspace_models.dart';
import '../core/theme.dart';
import '../core/voice_room_models.dart';
import '../widgets/discovery_interactions.dart';
import '../widgets/incoming_call_overlay.dart';
import '../widgets/origin_ui.dart';
import '../widgets/voice_room_floating_bubble.dart';
import '../widgets/voice_room_mini_bar.dart';
import 'auth_gate.dart';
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
  String _serviceCategoryKeyword = '';
  int _catalogEntry = 0;
  final _visited = {PlayerTab.home};
  bool _authOpening = false;
  bool _resettingGuestTab = false;

  Future<bool> _requireSignedIn() async {
    final state = ClubScope.of(context);
    if (!state.isLive || state.authenticated) return true;
    if (_authOpening) return false;
    _authOpening = true;
    try {
      return await ensureSignedIn(context);
    } finally {
      _authOpening = false;
    }
  }

  Future<void> _select(PlayerTab tab) async {
    if (tab == PlayerTab.orders || tab == PlayerTab.profile) {
      if (!await _requireSignedIn() || !mounted) return;
    }
    setState(() {
      _tab = tab;
      _visited.add(tab);
    });
  }

  Future<void> _find(FindMethod method) async {
    if (method == FindMethod.support) {
      if (!await _requireSignedIn() || !mounted) return;
    }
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
          _serviceCategoryKeyword = '';
          _catalogEntry++;
        }
        _find(method);
      },
      onServiceTags: (tags) {
        _serviceTags = tags;
        _serviceCategoryKeyword = '';
        _catalogEntry++;
        _find(FindMethod.services);
      },
      onServiceCategory: (categoryKeyword) {
        _serviceTags = [];
        _serviceCategoryKeyword = categoryKeyword;
        _catalogEntry++;
        _find(FindMethod.services);
      },
    ),
    PlayerTab.find => FindPlaymateScreen(
      isActive: _tab == PlayerTab.find,
      method: _method,
      onSelect: _find,
      serviceTags: _serviceTags,
      serviceCategoryKeyword: _serviceCategoryKeyword,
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
    final guestMode = state.isLive && !state.authenticated;
    final needsTabReset =
        guestMode && (_tab == PlayerTab.orders || _tab == PlayerTab.profile);
    final needsMethodReset =
        guestMode && _tab == PlayerTab.find && _method == FindMethod.support;
    if ((needsTabReset || needsMethodReset) && !_resettingGuestTab) {
      _resettingGuestTab = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _resettingGuestTab = false;
        if (!mounted) return;
        final current = ClubScope.of(context);
        if (!current.isLive || current.authenticated) return;
        setState(() {
          if (_tab == PlayerTab.orders || _tab == PlayerTab.profile) {
            _tab = PlayerTab.home;
          }
          if (_method == FindMethod.support) {
            _method = FindMethod.services;
          }
        });
      });
    }
    final activeTab = needsTabReset ? PlayerTab.home : _tab;
    final pages = [
      for (final tab in PlayerTab.values)
        _visited.contains(tab) ? _page(tab) : const SizedBox.shrink(),
    ];
    return AppFrame(
      child: Scaffold(
        body: Stack(
          children: [
            IndexedStack(index: activeTab.index, children: pages),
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
            _ClubNavigationBar(tab: activeTab, onSelect: _select),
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
  home(Icons.home_rounded, Icons.home_outlined, '首页'),
  find(Icons.sports_esports_rounded, Icons.sports_esports_outlined, '找陪玩'),
  orders(Icons.receipt_long_rounded, Icons.receipt_long_outlined, '订单'),
  profile(Icons.person_rounded, Icons.person_outline_rounded, '我的');

  const PlayerTab(this.icon, this.inactiveIcon, this.label);
  final IconData icon;
  final IconData inactiveIcon;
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
        color: Color(0xFAFFFFFF),
        border: Border(
          top: BorderSide(color: Color(0xFFE5E5EA), width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: List.generate(PlayerTab.values.length, (itemIndex) {
              final item = PlayerTab.values[itemIndex];
              final active = item == tab;
              return Expanded(
                child: TactilePressScale(
                  pressedScale: 0.94,
                  hapticOnPress: true,
                  child: InkResponse(
                    key: Key('tab-${item.name}'),
                    onTap: () => onSelect(item),
                    radius: 30,
                    child: Semantics(
                      selected: active,
                      label: item.label,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            active ? item.icon : item.inactiveIcon,
                            size: 24,
                            color: active
                                ? OriginColors.accent
                                : const Color(0xFF8E8E93),
                          ),
                          const SizedBox(height: 2.5),
                          Text(
                            item.label,
                            style: TextStyle(
                              color: active
                                  ? OriginColors.accent
                                  : const Color(0xFF8E8E93),
                              fontSize: 10.5,
                              height: 1.15,
                              fontWeight: active
                                  ? FontWeight.w700
                                  : FontWeight.w500,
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
