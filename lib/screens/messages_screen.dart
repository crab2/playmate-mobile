import 'dart:async';
import 'player_library_screen.dart';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/messages/conversation_list_pane.dart';
import '../widgets/messages/notice_list_pane.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';

enum MessagesTab { conversations, notices }

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({
    super.key,
    this.initialTab = MessagesTab.conversations,
  });

  final MessagesTab initialTab;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final session = state.noticeSession;
    if (state.isLive && session == null) {
      return const DetailScaffold(
        title: '消息中心',
        scene: BackdropScene.home,
        body: SignedInGate(
          title: '消息中心',
          subtitle: '登录后查看私聊、群聊与系统通知',
          safeTop: false,
          transparentBackdrop: true,
          child: SizedBox.shrink(),
        ),
      );
    }
    return _MessagesHub(
      key: ValueKey((state, session)),
      state: state,
      session: session,
      initialTab: initialTab,
    );
  }
}

class _MessagesHub extends StatefulWidget {
  const _MessagesHub({
    super.key,
    required this.state,
    required this.session,
    required this.initialTab,
  });

  final ClubState state;
  final NoticeSession? session;
  final MessagesTab initialTab;

  @override
  State<_MessagesHub> createState() => _MessagesHubState();
}

class _MessagesHubState extends State<_MessagesHub>
    with WidgetsBindingObserver {
  int _inviteCount = 0, _inviteGeneration = 0;
  StreamSubscription<dynamic>? _inviteEvents;
  Timer? _nextExpiry;
  Future<void> _refreshInvites() async {
    final generation = ++_inviteGeneration, owner = widget.session;
    if (owner == null || !_state.isLive || owner != _state.noticeSession) {
      return;
    }
    try {
      final result = await _state.playerLibrary.page(LibraryTab.invites, 1);
      if (!mounted ||
          generation != _inviteGeneration ||
          owner != _state.noticeSession) {
        return;
      }
      final remaining = <Duration>[];
      var count = 0;
      for (final row in result.rows) {
        if (row['inviteeUserId'].toString() != owner.account.id ||
            row['status'].toString() != '1') {
          continue;
        }
        final end = DateTime.tryParse('${row['expiresAt']}'),
            server = DateTime.tryParse('${row['serverTime']}');
        if (end != null && server != null) {
          final ttl = end.difference(server);
          if (ttl <= Duration.zero) continue;
          remaining.add(ttl);
        }
        count++;
      }
      setState(() => _inviteCount = count);
      _nextExpiry?.cancel();
      if (remaining.isNotEmpty) {
        remaining.sort();
        _nextExpiry = Timer(remaining.first, () {
          if (mounted) {
            setState(() => _inviteCount = 0);
            _refreshInvites();
          }
        });
      }
    } catch (_) {
      /* Keep the explicit inbox available for retry. */
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _refreshInvites();
  }

  @override
  void dispose() {
    _nextExpiry?.cancel();
    _inviteEvents?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  final GlobalKey<NoticeListPaneState> _noticesKey =
      GlobalKey<NoticeListPaneState>();
  late MessagesTab _tab = widget.initialTab;
  late final Set<MessagesTab> _mountedTabs = {widget.initialTab};
  bool _noticesCanMarkAll = false;
  bool _noticesBusy = false;

  ClubState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    if (_state.isLive) {
      WidgetsBinding.instance.addObserver(this);
      _inviteEvents = _state.chatSocket?.messages.listen((e) {
        if (e.event.startsWith('room.invite.')) _refreshInvites();
      });
      _refreshInvites();
      unawaited(_state.refreshAllUnreadCounts());
    }
  }

  void _selectTab(MessagesTab next) {
    if (_tab == next) return;
    setState(() {
      _tab = next;
      _mountedTabs.add(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final chatUnread = _state.chatUnreadCount ?? 0;
    final noticeUnread = _state.noticeUnreadCount ?? 0;
    final showMarkAll = _tab == MessagesTab.notices && _noticesCanMarkAll;

    return DetailScaffold(
      title: '消息中心',
      subtitle: '私聊、群聊与系统通知',
      scene: BackdropScene.home,
      actions: [
        if (_state.isLive)
          IconButton(
            tooltip: '同行邀请',
            icon: Badge(
              isLabelVisible: _inviteCount > 0,
              label: Text('$_inviteCount'),
              child: const Icon(Icons.group_add_outlined),
            ),
            onPressed: () async {
              await openPlayerLibrary(context, LibraryTab.invites);
              if (mounted) await _refreshInvites();
            },
          ),
        if (showMarkAll)
          TextButton(
            onPressed: _noticesBusy
                ? null
                : () => _noticesKey.currentState?.markAllRead(),
            style: TextButton.styleFrom(foregroundColor: OriginColors.accent),
            child: const Text('全部已读'),
          ),
      ],
      body: Column(
        children: [
          _MessagesTabBar(
            selected: _tab,
            chatUnread: chatUnread,
            noticeUnread: noticeUnread,
            onSelect: _selectTab,
          ),
          Expanded(
            child: IndexedStack(
              index: _tab.index,
              children: [
                _mountedTabs.contains(MessagesTab.conversations)
                    ? ConversationListPane(
                        state: _state,
                        session: widget.session,
                      )
                    : const SizedBox.shrink(),
                _mountedTabs.contains(MessagesTab.notices)
                    ? NoticeListPane(
                        key: _noticesKey,
                        state: _state,
                        session: widget.session,
                        onMarkAllStateChanged: (status) {
                          if (!mounted) return;
                          if (_noticesCanMarkAll != status.canMarkAll ||
                              _noticesBusy != status.busy) {
                            setState(() {
                              _noticesCanMarkAll = status.canMarkAll;
                              _noticesBusy = status.busy;
                            });
                          }
                        },
                      )
                    : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessagesTabBar extends StatelessWidget {
  const _MessagesTabBar({
    required this.selected,
    required this.chatUnread,
    required this.noticeUnread,
    required this.onSelect,
  });

  final MessagesTab selected;
  final int chatUnread;
  final int noticeUnread;
  final ValueChanged<MessagesTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: Color(0xF5FFFFFF),
        border: Border(bottom: BorderSide(color: OriginColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _MessagesTabButton(
              buttonKey: const Key('messages-tab-conversations'),
              icon: Icons.forum_rounded,
              label: '对话消息',
              unread: chatUnread,
              active: selected == MessagesTab.conversations,
              accent: OriginColors.accent,
              onTap: () => onSelect(MessagesTab.conversations),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _MessagesTabButton(
              buttonKey: const Key('messages-tab-notices'),
              icon: Icons.notifications_rounded,
              label: '系统通知',
              unread: noticeUnread,
              active: selected == MessagesTab.notices,
              accent: OriginColors.info,
              onTap: () => onSelect(MessagesTab.notices),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessagesTabButton extends StatelessWidget {
  const _MessagesTabButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.unread,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final int unread;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: unread > 0 ? '$label，$unread 条未读' : label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: active
                  ? (accent == OriginColors.accent
                        ? OriginColors.limeWash
                        : OriginColors.infoSoft)
                  : OriginColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: active
                    ? (accent == OriginColors.accent
                          ? OriginColors.limeSoftBorder
                          : OriginColors.infoBorder)
                    : TwitchDiscoveryColors.pillBorder,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: active ? accent : OriginColors.secondary,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active
                          ? OriginColors.text
                          : OriginColors.secondary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (unread > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: OriginColors.hot,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      unread > 99 ? '99+' : '$unread',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
