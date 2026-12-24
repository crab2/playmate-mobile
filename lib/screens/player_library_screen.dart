import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../core/app_state.dart';
import '../core/api/api_error.dart';
import '../core/api/json_codec.dart';
import '../features/discovery/catalog_mappers.dart';
import '../features/discovery/player_library.dart';
import '../widgets/origin_ui.dart';
import 'companion_detail_screen.dart';
import 'service_detail_screen.dart';
import 'room_text_chat_screen.dart';

export '../features/discovery/player_library.dart' show LibraryTab;

Future<void> openPlayerLibrary(
  BuildContext context,
  LibraryTab tab, {
  String profile = '',
}) async {
  final state = ClubScope.of(context);
  final owner = state.noticeSession;
  if (owner == null) return;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) =>
          _LibraryPage(tab: tab, profile: profile, state: state, owner: owner),
    ),
  );
}

class RelationButton extends StatefulWidget {
  const RelationButton({
    super.key,
    required this.follow,
    required this.id,
    required this.selected,
  });
  final bool follow, selected;
  final String id;
  @override
  State<RelationButton> createState() => _RelationState();
}

class _RelationState extends State<RelationButton> {
  late bool selected = widget.selected;
  bool busy = false;
  @override
  void didUpdateWidget(RelationButton old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) selected = widget.selected;
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final owner = state.noticeSession;
    return TextButton.icon(
      icon: Icon(selected ? Icons.bookmark : Icons.bookmark_outline),
      label: Text(
        widget.follow
            ? (selected ? '已关注' : '关注陪玩')
            : (selected ? '已收藏' : '收藏服务'),
      ),
      onPressed: busy || owner == null
          ? null
          : () async {
              final target = !selected;
              setState(() => busy = true);
              try {
                await state.playerLibrary.change(
                  widget.follow,
                  widget.id,
                  target,
                );
                if (mounted && owner == state.noticeSession) {
                  setState(() => selected = target);
                }
              } catch (e) {
                if (context.mounted && owner == state.noticeSession) {
                  showOriginMessage(
                    context,
                    e is ApiError ? e.message : '未收到变更确认，请重试',
                  );
                }
              } finally {
                if (mounted) setState(() => busy = false);
              }
            },
    );
  }
}

class _LibraryPage extends StatefulWidget {
  const _LibraryPage({
    required this.tab,
    required this.profile,
    required this.state,
    required this.owner,
  });
  final LibraryTab tab;
  final String profile;
  final ClubState state;
  final NoticeSession owner;
  @override
  State<_LibraryPage> createState() => _LibraryState();
}

class _LibraryState extends State<_LibraryPage> with WidgetsBindingObserver {
  late LibraryTab tab = widget.tab;
  List<Map<String, dynamic>> rows = [];
  int page = 1, total = 0, seq = 0, rating = 0;
  bool loading = true, writing = false;
  String? error;
  StreamSubscription<dynamic>? events;
  Timer? deadline;
  final pending = <(String, String), String>{};
  bool get current => mounted && widget.state.noticeSession == widget.owner;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (tab == LibraryTab.invites) {
      events = widget.state.chatSocket?.messages.listen((event) {
        if (event.event.startsWith('room.invite.') && current) _load(1);
      });
    }
    _load(1);
  }

  @override
  void dispose() {
    deadline?.cancel();
    events?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && current) _load(page);
  }

  Future<void> _load(int next) async {
    if (!current) return;
    final id = ++seq;
    deadline?.cancel();
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.state.playerLibrary.page(
        tab,
        next,
        profile: widget.profile,
        rating: rating,
      );
      if (!current || seq != id) return;
      final invalid =
          next == 1 &&
              (tab == LibraryTab.following || tab == LibraryTab.favorites)
          ? await widget.state.playerLibrary.invalid(
              tab == LibraryTab.following,
            )
          : <String>[];
      if (!current || seq != id) return;
      final now = DateTime.now();
      if (tab == LibraryTab.invites) {
        for (final row in result.rows) {
          final end = DateTime.tryParse(asString(row['expiresAt']));
          final server = DateTime.tryParse(asString(row['serverTime']));
          if (end != null && server != null) {
            row['_deadline'] = now.add(end.difference(server));
          }
        }
        final waits =
            result.rows
                .map((row) => row['_deadline'])
                .whereType<DateTime>()
                .where((d) => d.isAfter(now))
                .toList()
              ..sort();
        if (waits.isNotEmpty) {
          deadline = Timer(
            waits.first.difference(now) + const Duration(milliseconds: 100),
            () => _load(1),
          );
        }
      }
      setState(() {
        page = next;
        rows = [
          ...result.rows,
          for (final target in invalid) {'_invalid': target},
        ];
        total = result.total;
      });
    } catch (e) {
      if (current && seq == id) {
        setState(() => error = e is ApiError ? e.message : '读取失败，请重试');
      }
    } finally {
      if (current && seq == id) setState(() => loading = false);
    }
  }

  Future<void> _respond(String invite, String action) async {
    if (!current || writing) return;
    final key = (invite, action);
    setState(() => writing = true);
    try {
      final room = await widget.state.playerLibrary.respond(
        invite,
        action,
        pending.putIfAbsent(key, () => const Uuid().v4()),
      );
      if (!current) return;
      pending.remove(key);
      await _load(1);
      if (mounted && current && action == 'ACCEPT' && room.isNotEmpty) {
        await openChatVoiceRoom(
          context,
          widget.state,
          roomId: room,
          support: false,
        );
      }
    } catch (e) {
      if (!mounted || !current) return;
      if (e is ApiError && e.kind == ApiErrorKind.business) pending.remove(key);
      showOriginMessage(context, e is ApiError ? e.message : '结果待确认，请刷新或重试原操作');
      await _load(1);
    } finally {
      if (current) setState(() => writing = false);
    }
  }

  Widget _row(Map<String, dynamic> r) {
    if (r['_invalid'] != null) {
      final id = r['_invalid'] as String;
      return ListTile(
        title: Text(tab == LibraryTab.following ? '已失效的陪玩' : '已下架的服务'),
        trailing: TextButton(
          onPressed: writing
              ? null
              : () async {
                  final follow = tab == LibraryTab.following;
                  setState(() => writing = true);
                  try {
                    await widget.state.playerLibrary.change(follow, id, false);
                    if (current) await _load(1);
                  } catch (e) {
                    if (mounted && current) {
                      showOriginMessage(
                        context,
                        e is ApiError ? e.message : '移除失败，请重试',
                      );
                    }
                  } finally {
                    if (current) setState(() => writing = false);
                  }
                },
          child: const Text('移除'),
        ),
      );
    }
    if (tab == LibraryTab.refunds) {
      return ListTile(
        title: Text(asString(r['statusName'], asString(r['status']))),
        subtitle: Text(
          '购买单 ${asString(r['rechargeOrderNo'])} · ${asString(r['submittedTime'])}',
        ),
        trailing: Text('¥${asString(r['refundAmountCny'])}'),
      );
    }
    if (tab == LibraryTab.reviews) {
      return ListTile(
        title: Text(asString(r['authorName'], '匿名玩家')),
        subtitle: Text(
          [
            asString(r['serviceName']),
            asString(r['content']),
            if (asString(r['reply']).isNotEmpty) '陪玩回复：${r['reply']}',
          ].where((s) => s.isNotEmpty).join(' · '),
        ),
        trailing: Text('${asInt(r['score'])} 星'),
      );
    }
    if (tab == LibraryTab.invites) {
      final id = asId(r['inviteId']);
      final live =
          id.isNotEmpty &&
          asId(r['inviteeUserId']) == widget.owner.account.id &&
          asInt(r['status']) == 1 &&
          (r['_deadline'] is! DateTime ||
              (r['_deadline'] as DateTime).isAfter(DateTime.now()));
      return ListTile(
        title: Text(
          '${asString(r['remark']).isEmpty ? asString(r['nickname'], '会员') : r['remark']} 邀请你同行',
        ),
        subtitle: Text('有效至 ${asString(r['expiresAt']).replaceAll("T", " ")}'),
        trailing: !live
            ? null
            : Wrap(
                children: [
                  for (final action in ['REJECT', 'ACCEPT'])
                    TextButton(
                      onPressed:
                          writing ||
                              pending.keys.any(
                                (k) => k.$1 == id && k.$2 != action,
                              )
                          ? null
                          : () => _respond(id, action),
                      child: Text(action == 'ACCEPT' ? '加入' : '拒绝'),
                    ),
                ],
              ),
      );
    }
    final follow = tab == LibraryTab.following;
    final person = follow ? mapPlaymate(r) : null;
    final product = follow ? null : mapCatalogService(r);
    return ListTile(
      title: Text(person?.name ?? product!.name),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => person != null
                ? CompanionDetailScreen(companion: person)
                : ServiceDetailScreen(service: product!),
          ),
        );
        if (current) await _load(page);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ClubScope.of(context).noticeSession != widget.owner) {
      return const Scaffold(body: Center(child: Text('登录状态已变化，请返回')));
    }
    final library = tab == LibraryTab.following || tab == LibraryTab.favorites;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          library
              ? '我的关注与收藏'
              : tab == LibraryTab.reviews
              ? '玩家评价'
              : tab == LibraryTab.refunds
              ? '购买退款进度'
              : '同行邀请',
        ),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: loading ? null : () => _load(page),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (library)
            SegmentedButton<LibraryTab>(
              segments: const [
                ButtonSegment(
                  value: LibraryTab.following,
                  label: Text('关注的陪玩'),
                ),
                ButtonSegment(
                  value: LibraryTab.favorites,
                  label: Text('收藏的服务'),
                ),
              ],
              selected: {tab},
              onSelectionChanged: (v) {
                tab = v.first;
                _load(1);
              },
            ),
          if (tab == LibraryTab.reviews)
            DropdownButton<int>(
              value: rating,
              items: [
                for (final e in const {
                  0: '全部评分',
                  1: '好评',
                  2: '中评',
                  3: '差评',
                }.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) {
                rating = v ?? 0;
                _load(1);
              },
            ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                ? Center(
                    child: TextButton(
                      onPressed: () => _load(page),
                      child: Text('$error · 重试'),
                    ),
                  )
                : rows.isEmpty
                ? const Center(child: Text('暂无记录'))
                : ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (_, i) => _row(rows[i]),
                  ),
          ),
          if (!loading &&
              tab != LibraryTab.invites &&
              (page > 1 || page * 20 < total))
            SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: page > 1 ? () => _load(page - 1) : null,
                    child: const Text('上一页'),
                  ),
                  Text('第 $page 页'),
                  TextButton(
                    onPressed: page * 20 < total ? () => _load(page + 1) : null,
                    child: const Text('下一页'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
