import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/mock_data.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/notices/notice_repository.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'order_detail_screen.dart';
import 'profile_identity_screen.dart';
import 'wallet_detail_screen.dart';

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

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
          subtitle: '登录后查看系统通知',
          safeTop: false,
          transparentBackdrop: true,
          child: SizedBox.shrink(),
        ),
      );
    }
    return _MessageList(
      key: ValueKey((state, session)),
      state: state,
      session: session,
    );
  }
}

enum _MessageFilter {
  all('全部'),
  order('订单', category: NoticeCategory.order, demo: MessageCategory.order),
  money('资金', category: NoticeCategory.money, demo: MessageCategory.payment),
  afterSale('售后', demo: MessageCategory.afterSale),
  system('系统', category: NoticeCategory.system, demo: MessageCategory.system);

  const _MessageFilter(this.label, {this.category, this.demo});

  final String label;
  final NoticeCategory? category;
  final MessageCategory? demo;
}

class _MessageList extends StatefulWidget {
  const _MessageList({super.key, required this.state, required this.session});

  final ClubState state;
  final NoticeSession? session;

  @override
  State<_MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<_MessageList> {
  _MessageFilter _filter = _MessageFilter.all;
  List<UserNotice> _notices = const [];
  final _confirmedRead = <String>{};
  int _pageNo = 0;
  int _queryId = 0;
  bool _hasMore = false;
  bool _loading = false;
  bool _working = false;
  ({String message, bool more})? _loadError;

  ClubState get _state => widget.state;
  bool get _sameSession => widget.session == _state.noticeSession;

  @override
  void initState() {
    super.initState();
    if (_state.isLive) unawaited(_refresh());
  }

  Future<void> _refresh() =>
      Future.wait([_loadPage(), _state.refreshUnreadMessages()]);

  void _selectFilter(_MessageFilter filter) {
    if (_filter == filter || _working) return;
    setState(() {
      _filter = filter;
      _notices = const [];
      _confirmedRead.clear();
      _pageNo = 0;
      _hasMore = false;
    });
    if (_state.isLive) unawaited(_loadPage());
  }

  Future<void> _loadPage({bool more = false}) async {
    if (!mounted ||
        !_sameSession ||
        _working ||
        (more && (_loading || !_hasMore))) {
      return;
    }
    final queryId = ++_queryId;
    final pageNo = more ? _pageNo + 1 : 1;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final page = await _state.notices!.page(
        pageNo: pageNo,
        category: _filter.category,
      );
      if (!mounted || !_sameSession || _queryId != queryId) return;
      setState(() {
        _notices = more
            ? {
                for (final notice in [..._notices, ...page.list])
                  notice.id: notice,
              }.values.toList()
            : page.list;
        if (!more) _confirmedRead.clear();
        _pageNo = pageNo;
        _hasMore =
            page.list.isNotEmpty &&
            pageNo * NoticeRepository.pageSize < page.total;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || !_sameSession || _queryId != queryId) return;
      setState(() {
        _loadError = (
          message: error is ApiError ? error.message : '消息加载失败',
          more: more,
        );
        _loading = false;
      });
    }
  }

  bool _isRead(UserNotice notice) =>
      notice.read || _confirmedRead.contains(notice.id);

  Future<void> _actOnNotice({
    String? noticeId,
    bool markRead = true,
    Future<Widget> Function()? destination,
  }) async {
    if (!mounted || !_sameSession || _loading || _working) return;
    setState(() => _working = true);
    try {
      if (markRead) {
        await _state.markNoticesRead(noticeId: noticeId);
        if (!mounted || !_sameSession) return;
        setState(() {
          if (noticeId == null) {
            _confirmedRead.addAll(_notices.map((notice) => notice.id));
          } else {
            _confirmedRead.add(noticeId);
          }
        });
      }
      if (destination != null) {
        final screen = await destination();
        if (mounted && _sameSession) unawaited(pushScreen(context, screen));
      }
    } catch (error) {
      if (mounted && _sameSession) {
        showOriginMessage(
          context,
          error is ApiError ? error.message : '消息操作失败，请重试',
        );
      }
    } finally {
      if (mounted && _sameSession) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLive = _state.isLive;
    final unreadCount = _state.unreadCount;
    final demoMessages = isLive
        ? const <ClubMessage>[]
        : MockData.messages
              .where(
                (message) =>
                    _filter.demo == null || _filter.demo == message.category,
              )
              .toList();
    final count = isLive ? _notices.length : demoMessages.length;
    final canMarkAll =
        (unreadCount ?? 0) > 0 || _notices.any((notice) => !_isRead(notice));
    final list = ListView.builder(
      padding: pagePadding,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: count + 2,
      itemBuilder: (context, index) {
        if (index == 0) return _buildHeader(isLive, unreadCount);
        if (index == count + 1) return _buildFooter(count);
        return isLive
            ? _buildNotice(_notices[index - 1])
            : _buildDemoMessage(demoMessages[index - 1]);
      },
    );

    return DetailScaffold(
      title: '消息中心',
      subtitle: '订单动态与服务通知',
      scene: BackdropScene.home,
      actions: [
        if (canMarkAll)
          TextButton(
            onPressed: _working || _loading
                ? null
                : isLive
                ? () => _actOnNotice()
                : _state.markAllMessagesRead,
            style: TextButton.styleFrom(foregroundColor: OriginColors.signal),
            child: const Text('全部已读'),
          ),
      ],
      body: isLive ? RefreshIndicator(onRefresh: _refresh, child: list) : list,
    );
  }

  Widget _buildHeader(bool isLive, int? unreadCount) {
    final hasUnread = (unreadCount ?? 0) > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TwitchCard(
          backgroundColor: TwitchDiscoveryColors.cardGlass,
          borderColor: hasUnread
              ? TwitchDiscoveryColors.violet.withValues(alpha: .55)
              : null,
          child: Row(
            children: [
              Icon(
                hasUnread
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                color: hasUnread
                    ? OriginColors.hot
                    : TwitchDiscoveryColors.supportMint,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  unreadCount == null ? '未读数暂不可用' : '$unreadCount 条未读消息',
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final filter in _MessageFilter.values)
                if (!isLive || filter != _MessageFilter.afterSale)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TwitchCategoryPill(
                      label: !isLive && filter == _MessageFilter.money
                          ? '支付'
                          : filter.label,
                      selected: _filter == filter,
                      selectedColor: TwitchDiscoveryColors.violet,
                      onTap: () => _selectFilter(filter),
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildFooter(int count) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError case final error?) {
      return TwitchEmptyState(
        icon: Icons.error_outline_rounded,
        title: error.more ? '加载更多消息失败' : '消息加载失败',
        subtitle: error.message == '消息加载失败' ? null : error.message,
        actionLabel: '重试',
        onAction: error.more ? () => _loadPage(more: true) : _refresh,
      );
    }
    if (count == 0) {
      return TwitchEmptyState(
        icon: Icons.mark_email_read_outlined,
        title: _filter == _MessageFilter.all ? '暂无消息' : '当前分类暂无消息',
      );
    }
    if (_hasMore) {
      return Center(
        child: TextButton(
          onPressed: _working ? null : () => _loadPage(more: true),
          child: const Text('加载更多'),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildNotice(UserNotice notice) {
    final orderId = notice.playerOrderId;
    final destination = orderId != null
        ? (
            label: '查看订单',
            open: () async => OrderDetailScreen(
              order:
                  _state.orderById(orderId) ??
                  await _state.refreshOrder(orderId),
            ),
          )
        : switch (notice.actionType) {
            'OPEN_PLAYER_WALLET' => (
              label: '查看账户明细',
              open: () async => const WalletDetailScreen(),
            ),
            'OPEN_IDENTITY' || 'OPEN_APPLICATION' => (
              label: '查看身份',
              open: () async => const ProfileIdentityScreen(),
            ),
            _ => null,
          };
    final read = _isRead(notice);
    final (category, icon) = switch (notice.category) {
      NoticeCategory.order => ('订单', Icons.receipt_long_rounded),
      NoticeCategory.money => ('资金', Icons.account_balance_wallet_rounded),
      NoticeCategory.system => ('系统', Icons.shield_outlined),
      null => ('通知', Icons.notifications_outlined),
    };
    return _MessageCard(
      title: notice.title,
      content: notice.content,
      time: notice.createdTime?.toString().substring(0, 16) ?? '',
      category: category,
      icon: icon,
      read: read,
      actionLabel: destination?.label,
      onTap: _working || _loading || (read && destination == null)
          ? null
          : () => _actOnNotice(
              noticeId: notice.id,
              markRead: !read,
              destination: destination?.open,
            ),
    );
  }

  Widget _buildDemoMessage(ClubMessage message) => _MessageCard(
    title: message.title,
    content: message.content,
    time: message.time,
    category: message.categoryLabel,
    icon: message.icon,
    read: _state.isMessageRead(message.id),
    actionLabel: message.orderId == null ? null : '查看订单',
    onTap: () {
      _state.markMessageRead(message.id);
      if (message.orderId case final orderId?) {
        pushScreen(
          context,
          OrderDetailScreen(order: MockData.orderById(orderId)),
        );
      }
    },
  );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.title,
    required this.content,
    required this.time,
    required this.category,
    required this.icon,
    required this.read,
    this.actionLabel,
    this.onTap,
  });

  final String title, content, time, category;
  final IconData icon;
  final bool read;
  final String? actionLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(
      label: read ? '已读' : '未读',
      child: TwitchCard(
        backgroundColor: TwitchDiscoveryColors.cardGlass,
        borderColor: read
            ? null
            : TwitchDiscoveryColors.violet.withValues(alpha: .55),
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: read
                  ? OriginColors.info
                  : TwitchDiscoveryColors.violetText,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (!read) ...[
                        const Icon(
                          Icons.circle,
                          size: 7,
                          color: OriginColors.hot,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: OriginColors.text,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (content.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      content,
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TagPill(label: category),
                      if (time.isNotEmpty)
                        Text(
                          time,
                          style: const TextStyle(
                            color: OriginColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      if (actionLabel case final label?)
                        Text(
                          label,
                          style: const TextStyle(
                            color: OriginColors.signal,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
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
