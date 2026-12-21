import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'order_detail_screen.dart';
import 'payment_screen.dart';
import 'voice_room_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, this.isActive = true});

  final bool isActive;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String filter = '全部';
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ClubScope.maybeOf(context);
      if (state != null && state.isLive && state.authenticated) {
        state.loadOrders();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _selectFilter(String label) {
    if (filter == label) return;
    setState(() => filter = label);
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return SignedInGate(
      title: '我的订单',
      subtitle: '查看服务安排与处理进度',
      scene: BackdropScene.orders,
      isActive: widget.isActive,
      child: _buildOrders(context, state),
    );
  }

  Widget _buildOrders(BuildContext context, ClubState state) {
    final source = state.orders;
    final pendingCount = source.where((order) {
      return _isPending(state, order);
    }).length;
    final filterOptions = [
      const _OrderFilterOption(id: 'all', label: '全部'),
      _OrderFilterOption(id: 'pending', label: '待处理', count: pendingCount),
      const _OrderFilterOption(id: 'active', label: '进行中'),
      const _OrderFilterOption(id: 'completed', label: '已完成'),
    ];
    final orders = source.where((order) {
      final status = _effectiveStatus(state, order);
      if (filter == '全部') {
        return true;
      }
      if (filter == '待处理') {
        return _isPending(state, order);
      }
      if (filter == '进行中') {
        return status == '匹配中' ||
            status == '服务中' ||
            status == '审核中' ||
            status == '待开始' ||
            status == '待接单';
      }
      return status == '已完成' || status == '已取消';
    }).toList();
    final filterIndex = filterOptions.indexWhere(
      (option) => option.label == filter,
    );

    return AppBackdrop(
      scene: BackdropScene.orders,
      safeTop: false,
      phaseIndex: filterIndex < 0 ? 0 : filterIndex,
      isActive: widget.isActive,
      child: Column(
        children: [
          _OrdersPinnedHeader(
            totalCount: source.length,
            pendingCount: pendingCount,
            filterOptions: filterOptions,
            selectedFilter: filter,
            onFilterChanged: _selectFilter,
          ),
          Expanded(
            child: RefreshIndicator(
              color: OriginColors.accent,
              onRefresh: () async {
                if (state.isLive) await state.loadOrders();
              },
              child: CustomScrollView(
                controller: _scrollController,
                key: const PageStorageKey('orders-scroll'),
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (state.isLive && state.ordersLoading && source.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (state.isLive &&
                      state.ordersError != null &&
                      source.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Surface(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(state.ordersError!),
                                const SizedBox(height: 12),
                                PrimaryButton(
                                  label: '重新加载',
                                  icon: Icons.refresh_rounded,
                                  onPressed: state.loadOrders,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  else if (orders.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: TwitchEmptyState(
                            icon: Icons.receipt_long_rounded,
                            title: filter == '全部' ? '暂无订单' : '暂无$filter订单',
                            subtitle: filter == '全部'
                                ? '提交服务需求后，订单会出现在这里。'
                                : '切换上方状态标签可查看其他订单。',
                            accent: OriginColors.info,
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                      sliver: SliverList.separated(
                        itemCount: orders.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 16),
                        itemBuilder: (context, index) => _buildOrderItem(
                          context,
                          state,
                          orders[index],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderItem(BuildContext context, ClubState state, ClubOrder order) {
    final paid = !state.isLive && state.paidOrderIds.contains(order.id);
    final accepted = !state.isLive && state.isOrderAccepted(order.id);
    final reviewed = state.orderReviewFor(order.id) != null;
    final currency = order.fundName.isNotEmpty
        ? order.fundName
        : state.playerCurrencyName;

    return _OrderCard(
      order: order,
      currency: currency,
      overrideStatus: accepted ? '已完成' : (paid ? '已支付' : null),
      overrideDescription: accepted
          ? (reviewed ? '服务已验收并完成评价。' : '服务已验收，可以评价本次服务。')
          : null,
      overrideAction: accepted && !reviewed ? '去评价' : null,
      onTap: () => pushScreen(context, OrderDetailScreen(order: order)),
      onAction: () => _handleOrderAction(context, state, order, paid),
    );
  }

  Future<void> _handleOrderAction(
    BuildContext context,
    ClubState state,
    ClubOrder order,
    bool paid,
  ) async {
    if ((order.status == '待支付' || order.canPay) && !paid) {
      await pushScreen(context, PaymentScreen(order: order));
      return;
    }
    if (order.canEnterOrderRoom ||
        (!state.isLive &&
            (order.status == '服务中' || order.status == '待开始' || paid))) {
      try {
        await state.enterPlayerOrderRoom(order);
        if (context.mounted) {
          await pushScreen(context, const VoiceRoomScreen());
        }
      } on ApiError catch (error) {
        if (context.mounted) {
          showOriginMessage(context, error.message);
        }
      } catch (_) {
        if (context.mounted) {
          showOriginMessage(context, '订单房暂不可用，请稍后重试');
        }
      }
      return;
    }
    await pushScreen(context, OrderDetailScreen(order: order));
  }

  bool _isPending(ClubState state, ClubOrder order) {
    final status = _effectiveStatus(state, order);
    return (order.tone == OrderTone.warning ||
            status == '待支付' ||
            status == '待验收' ||
            status == '售后中') &&
        status != '已完成';
  }

  String _effectiveStatus(ClubState state, ClubOrder order) {
    if (state.isLive) return order.status;
    if (state.isOrderAccepted(order.id)) return '已完成';
    if (state.paidOrderIds.contains(order.id)) return '已支付';
    return order.status;
  }
}

class _OrdersPinnedHeader extends StatelessWidget {
  const _OrdersPinnedHeader({
    required this.totalCount,
    required this.pendingCount,
    required this.filterOptions,
    required this.selectedFilter,
    required this.onFilterChanged,
  });

  final int totalCount;
  final int pendingCount;
  final List<_OrderFilterOption> filterOptions;
  final String selectedFilter;
  final ValueChanged<String> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xF5FFFFFF),
        border: Border(
          bottom: BorderSide(color: OriginColors.border),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: OriginColors.accent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '我的订单',
                          style: TextStyle(
                            color: OriginColors.text,
                            fontSize: 18.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          '查看审核、支付、服务与售后进度',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: OriginColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: OriginColors.raised,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: OriginColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (pendingCount > 0) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: TwitchDiscoveryColors.liveHot,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Text(
                          '$totalCount 笔订单',
                          style: const TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _OrderFilterBar(
                options: filterOptions,
                selectedLabel: selectedFilter,
                onChanged: onFilterChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderFilterOption {
  const _OrderFilterOption({required this.id, required this.label, this.count});

  final String id;
  final String label;
  final int? count;
}

class _OrderFilterBar extends StatelessWidget {
  const _OrderFilterBar({
    required this.options,
    required this.selectedLabel,
    required this.onChanged,
  });

  final List<_OrderFilterOption> options;
  final String selectedLabel;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final selectedIndex = options.indexWhere(
      (option) => option.label == selectedLabel,
    );
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: OriginColors.deck,
        border: Border.all(color: OriginColors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / options.length;
          return Stack(
            fit: StackFit.expand,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: selectedIndex.toDouble()),
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                builder: (context, position, child) => Transform.translate(
                  offset: Offset(segmentWidth * position, 0),
                  child: child,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: segmentWidth,
                    height: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: OriginColors.surface,
                          border: Border.all(color: OriginColors.border),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: const [
                            BoxShadow(
                              color: OriginColors.cardShadow,
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Container(
                              width: 20,
                              height: 2.5,
                              decoration: BoxDecoration(
                                color: OriginColors.accent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: options.map((option) {
                  final selected = option.label == selectedLabel;
                  return Expanded(
                    child: Semantics(
                      button: true,
                      selected: selected,
                      label: option.count == null
                          ? option.label
                          : '${option.label}，${option.count} 笔',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: ValueKey('order-filter-${option.id}'),
                          onTap: () => onChanged(option.label),
                          borderRadius: BorderRadius.circular(8),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      option.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: selected
                                            ? OriginColors.text
                                            : OriginColors.muted,
                                        fontSize: 12,
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (option.count case final count?) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      height: 16,
                                      constraints: const BoxConstraints(
                                        minWidth: 16,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? OriginColors.signal
                                            : OriginColors.raised,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        '$count',
                                        style: TextStyle(
                                          color: selected
                                              ? OriginColors.ink
                                              : OriginColors.secondary,
                                          fontSize: 10,
                                          height: 1,
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.currency,
    required this.onTap,
    required this.onAction,
    this.overrideStatus,
    this.overrideDescription,
    this.overrideAction,
  });

  final ClubOrder order;
  final String currency;
  final VoidCallback onTap;
  final VoidCallback onAction;
  final String? overrideStatus;
  final String? overrideDescription;
  final String? overrideAction;

  @override
  Widget build(BuildContext context) {
    final effectiveStatus = overrideStatus ?? order.status;
    final pendingPay = effectiveStatus == '待支付';
    final inService = effectiveStatus == '服务中';
    final pendingAcceptance = effectiveStatus == '待验收';
    final actionText =
        overrideAction ?? (overrideStatus != null ? '查看详情' : order.action);
    final summaryText =
        overrideDescription ??
        (overrideStatus == '已支付'
            ? '支付已完成，等待陪玩确认开始。'
            : order.description);
    final borderColor = pendingPay
        ? OriginColors.limeSoftBorder
        : inService
        ? OriginColors.infoBorder
        : pendingAcceptance
        ? OriginColors.warningBorder
        : OriginColors.border;
    final cardGradient = pendingPay
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [OriginColors.surface, Color(0xFFF9FEEB)],
          )
        : inService
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [OriginColors.surface, Color(0xFFF2FCFA)],
          )
        : pendingAcceptance
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [OriginColors.surface, Color(0xFFFFFDF2)],
          )
        : null;
    final timeText = _formatOrderTimestamp(order.updatedAt);

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: cardGradient == null ? OriginColors.surface : null,
          gradient: cardGradient,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: pendingPay
                  ? OriginColors.elevatedShadow
                  : OriginColors.cardShadow,
              blurRadius: pendingPay ? 16 : 12,
              offset: Offset(0, pendingPay ? 6 : 4),
            ),
            const BoxShadow(
              color: OriginColors.cardShadowSoft,
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        order.number,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.muted,
                          fontSize: 12,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _OrderStatusBadge(
                      label: effectiveStatus,
                      tone: overrideStatus == null
                          ? order.tone
                          : OrderTone.success,
                      inService: inService,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  order.serviceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.text,
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                _OrderMetaLine(
                  skuName: order.skuName,
                  playmateName: order.playmateName,
                  memberCount: order.memberCount,
                  highlightPlaymate: pendingPay || inService,
                ),
                if (summaryText.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    summaryText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OriginColors.muted,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: OriginColors.divider,
                  ),
                ),
                _OrderCardFooter(
                  amount: order.amount,
                  currency: currency,
                  timeText: timeText,
                  highlightPrice: pendingPay,
                  inService: inService,
                  actionText: actionText,
                  onAction: onAction,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderStatusBadge extends StatelessWidget {
  const _OrderStatusBadge({
    required this.label,
    required this.tone,
    this.inService = false,
  });

  final String label;
  final OrderTone tone;
  final bool inService;

  Color get _color {
    if (inService) return OriginColors.info;
    return switch (tone) {
      OrderTone.warning => OriginColors.warning,
      OrderTone.accent => OriginColors.accent,
      OrderTone.success => OriginColors.success,
      OrderTone.danger => OriginColors.danger,
      OrderTone.muted => OriginColors.secondary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        border: Border.all(color: color.withValues(alpha: .30)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderMetaLine extends StatelessWidget {
  const _OrderMetaLine({
    required this.skuName,
    required this.playmateName,
    required this.memberCount,
    this.highlightPlaymate = false,
  });

  final String skuName;
  final String playmateName;
  final int memberCount;
  final bool highlightPlaymate;

  @override
  Widget build(BuildContext context) {
    final hasPlaymate = playmateName.isNotEmpty;
    final hasTeam = !hasPlaymate && memberCount > 1;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (skuName.isNotEmpty)
          Text(
            skuName,
            style: const TextStyle(
              color: OriginColors.secondary,
              fontSize: 12.5,
              height: 1.3,
              fontWeight: FontWeight.w500,
            ),
          ),
        if (hasPlaymate) ...[
          if (skuName.isNotEmpty)
            const Text(
              '·',
              style: TextStyle(
                color: OriginColors.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.person_outline_rounded,
                size: 14.5,
                color: OriginColors.muted,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  '陪玩 $playmateName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: highlightPlaymate
                        ? OriginColors.info
                        : OriginColors.secondary,
                    fontSize: 12.5,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ] else if (hasTeam) ...[
          if (skuName.isNotEmpty)
            const Text(
              '·',
              style: TextStyle(
                color: OriginColors.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          Text(
            '$memberCount 人小队',
            style: const TextStyle(
              color: OriginColors.muted,
              fontSize: 12.5,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _OrderCardFooter extends StatelessWidget {
  const _OrderCardFooter({
    required this.amount,
    required this.currency,
    required this.timeText,
    required this.highlightPrice,
    required this.inService,
    required this.actionText,
    required this.onAction,
  });

  final int amount;
  final String currency;
  final String timeText;
  final bool highlightPrice;
  final bool inService;
  final String actionText;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final useLimeCta = highlightPrice || actionText == '去验收';
    final useMintCta = !useLimeCta && (inService || actionText == '进入订单房');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$amount',
                      style: TextStyle(
                        color: highlightPrice
                            ? OriginColors.accent
                            : OriginColors.text,
                        fontSize: 22,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    TextSpan(
                      text: ' $currency',
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (timeText.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  timeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.muted,
                    fontSize: 11.5,
                    height: 1.15,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (useLimeCta)
          FilledButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.chevron_right_rounded, size: 17),
            iconAlignment: IconAlignment.end,
            label: Text(actionText),
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 38),
              backgroundColor: OriginColors.signal,
              foregroundColor: OriginColors.ink,
              side: const BorderSide(color: OriginColors.limeBorder),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          )
        else if (useMintCta)
          OutlinedButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.chevron_right_rounded, size: 17),
            iconAlignment: IconAlignment.end,
            label: Text(actionText),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 38),
              foregroundColor: OriginColors.infoDeep,
              backgroundColor: OriginColors.infoSoft,
              side: const BorderSide(color: OriginColors.infoBorder),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          )
        else
          OutlinedButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.chevron_right_rounded, size: 17),
            iconAlignment: IconAlignment.end,
            label: Text(actionText),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 38),
              foregroundColor: OriginColors.text,
              backgroundColor: OriginColors.surfaceRaised,
              side: const BorderSide(color: OriginColors.borderStrong),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
      ],
    );
  }
}

String _formatOrderTimestamp(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final isoMatch = RegExp(
    r'^\d{4}-(\d{2}-\d{2})[T ](\d{2}:\d{2})',
  ).firstMatch(trimmed);
  if (isoMatch != null) {
    return '${isoMatch.group(1)} ${isoMatch.group(2)}';
  }
  return trimmed;
}
