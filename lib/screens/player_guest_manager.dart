import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../core/app_state.dart';
import '../core/api/api_error.dart';
import '../core/api/json_codec.dart';
import '../widgets/origin_ui.dart';

void openGuestManager(BuildContext context, ClubState state, String room) {
  final owner = state.noticeSession;
  if (owner != null) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => _GuestManager(state, owner, room)),
    );
  }
}

class _GuestManager extends StatefulWidget {
  const _GuestManager(this.state, this.owner, this.room);
  final ClubState state;
  final NoticeSession owner;
  final String room;
  @override
  State<_GuestManager> createState() => _ManagerState();
}

class _ManagerState extends State<_GuestManager> {
  bool loading = true, working = false;
  bool directoryFailed = false;
  int page = 1, total = 0, seq = 0, limit = 0, count = 0;
  List<Map<String, dynamic>> friends = [], sent = [];
  Set<String> excluded = {};
  String? error;
  StreamSubscription<dynamic>? sub;
  final pending = <String, String>{};
  bool get current => mounted && widget.state.noticeSession == widget.owner;
  @override
  void initState() {
    super.initState();
    sub = widget.state.chatSocket?.messages.listen((e) {
      if (current &&
          (e.event.startsWith('room.invite.') ||
              e.event == 'room.member.changed')) {
        load(page);
      }
    });
    load(1);
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  Future<void> load(int next) async {
    final gen = ++seq;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final repo = widget.state.playerLibrary;
      final (room, invites, directory) = await (
        repo.guestRoom(widget.room),
        repo.sent(widget.room),
        repo
            .friends(next)
            .catchError(
              (Object e) => <String, dynamic>{'failed': true, 'list': []},
            ),
      ).wait;
      if (!current || gen != seq) return;
      final raw = directory['list'];
      if (raw is! List) throw const FormatException();
      setState(() {
        directoryFailed = directory['failed'] == true;
        total = asInt(directory['total']);
        page = next;
        limit = asInt(room['guestLimit']);
        count = asInt(room['activeGuestCount']);
        sent = invites;
        excluded = {
          widget.owner.account.id,
          ...asStringList(room['pendingGuestUserIds']),
          for (final i in invites) asId(i['inviteeUserId']),
          for (final m in (room['members'] as List? ?? []).whereType<Map>())
            if (asInt(m['userType']) == 2 && m['inRoom'] != false)
              asId(m['userId']),
        };
        friends = raw.whereType<Map>().map(asJsonMap).toList();
      });
    } catch (e) {
      if (current && gen == seq) {
        setState(() => error = e is ApiError ? e.message : '读取失败，请刷新');
      }
    } finally {
      if (current && gen == seq) setState(() => loading = false);
    }
  }

  Future<void> change(String id, bool cancel) async {
    if (!current || working || id.isEmpty) return;
    setState(() => working = true);
    final key = '$cancel:$id';
    try {
      await widget.state.playerLibrary.writeGuest(
        widget.room,
        id,
        cancel,
        pending.putIfAbsent(key, () => const Uuid().v4()),
      );
      pending.remove(key);
    } catch (e) {
      if (e is ApiError && e.kind == ApiErrorKind.business) pending.remove(key);
      if (mounted && current) {
        showOriginMessage(context, e is ApiError ? e.message : '结果待确认，请刷新后重试');
      }
    } finally {
      if (current) {
        setState(() => working = false);
        await load(page);
      }
    }
  }

  String name(Map<String, dynamic> r) =>
      asString(r['remark'], asString(r['nickname'], '会员'));
  @override
  Widget build(BuildContext context) {
    if (ClubScope.of(context).noticeSession != widget.owner) {
      return const Scaffold(body: Center(child: Text('账号已切换，请返回')));
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('同行邀请'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: loading ? null : () => load(page),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Center(
              child: TextButton(
                onPressed: () => load(page),
                child: Text('$error · 重试'),
              ),
            )
          : ListView(
              children: [
                ListTile(
                  title: Text('已入房 $count / $limit 人'),
                  subtitle: const Text('邀请不占名额，好友接受后加入。'),
                ),
                if (sent.isNotEmpty) const ListTile(title: Text('待回应邀请')),
                for (final i in sent)
                  ListTile(
                    title: Text(name(i)),
                    trailing: TextButton(
                      onPressed: working
                          ? null
                          : () => change(asId(i['inviteId']), true),
                      child: const Text('撤回'),
                    ),
                  ),
                if (count < limit) ...[
                  const ListTile(title: Text('从好友中邀请')),
                  if (directoryFailed)
                    TextButton(
                      onPressed: () => load(page),
                      child: const Text('好友列表读取失败，重试'),
                    ),
                  if (!directoryFailed && friends.isEmpty)
                    const ListTile(title: Text('暂无好友')),
                  for (final f in friends)
                    ListTile(
                      title: Text(name(f)),
                      trailing: TextButton(
                        onPressed:
                            working || excluded.contains(asId(f['userId']))
                            ? null
                            : () => change(asId(f['userId']), false),
                        child: Text(
                          excluded.contains(asId(f['userId']))
                              ? '已在房或已邀请'
                              : '邀请',
                        ),
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: page > 1 ? () => load(page - 1) : null,
                        child: const Text('上一页'),
                      ),
                      Text('$page'),
                      TextButton(
                        onPressed: page * 20 < total
                            ? () => load(page + 1)
                            : null,
                        child: const Text('下一页'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}
