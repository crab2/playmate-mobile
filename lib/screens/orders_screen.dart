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
              color: OriginColors.signal,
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
        color: Color(0xDE070B10),
        border: Border(
          bottom: BorderSide(color: Color(0xFF1F2B38)),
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
                      color: OriginColors.signal,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '我的订单',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          '查看审核、支付、服务与售后进度',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: OriginColors.secondary,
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
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: TwitchDiscoveryColors.pillBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: TwitchDiscoveryColors.pillBorder,
                      ),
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
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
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
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: TwitchDiscoveryColors.deckBg,
        border: Border.all(color: TwitchDiscoveryColors.pillBorder),
        borderRadius: BorderRadius.circular(11),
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
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              TwitchDiscoveryColors.violet.withValues(
                                alpha: .24,
                              ),
                              TwitchDiscoveryColors.violet.withValues(
                                alpha: .08,
                              ),
                            ],
                          ),
                          border: Border.all(
                            color: TwitchDiscoveryColors.violet.withValues(
                              alpha: .65,
                            ),
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: 24,
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: OriginColors.signal,
                              borderRadius: BorderRadius.circular(2),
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
                                            ? Colors.white
                                            : OriginColors.secondary,
                                        fontSize: 12,
                                        fontWeight: selected
                                            ? FontWeight.w900
                                            : FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (option.count case final count?) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      height: 17,
                                      constraints: const BoxConstraints(
                                        minWidth: 17,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? OriginColors.signal
                                            : TwitchDiscoveryColors.pillBg,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        '$count',
                                        style: TextStyle(
                                          color: selected
                                              ? OriginColors.bgDeep
                                              : OriginColors.secondary,
                                          fontSize: 10,
                                          height: 1,
                                          fontWeight: FontWeight.w900,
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
        ? OriginColors.signal.withValues(alpha: .65)
        : inService
        ? TwitchDiscoveryColors.violet.withValues(alpha: .65)
        : pendingAcceptance
        ? OriginColors.warning.withValues(alpha: .55)
        : const Color(0xFF2D3C4E);
    final timeText = _formatOrderTimestamp(order.updatedAt);

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF192331), Color(0xFF131B26)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: borderColor,
            width: pendingPay || inService ? 1.2 : 1.0,
          ),
          boxShadow: [
            const BoxShadow(
              color: Color(0x47020509),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
            if (pendingPay)
              BoxShadow(
                color: OriginColors.signal.withValues(alpha: .08),
                blurRadius: 12,
              )
            else if (inService)
              BoxShadow(
                color: TwitchDiscoveryColors.violet.withValues(alpha: .10),
                blurRadius: 12,
              ),
          ],
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
                          fontSize: 11.5,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    StatusPill(
                      label: effectiveStatus,
                      tone: overrideStatus == null
                          ? order.tone
                          : OrderTone.success,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  order.serviceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    height: 1.25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                _OrderMetaLine(
                  skuName: order.skuName,
                  playmateName: order.playmateName,
                  memberCount: order.memberCount,
                ),
                if (summaryText.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    summaryText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF8A99A8),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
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

class _OrderMetaLine extends StatelessWidget {
  const _OrderMetaLine({
    required this.skuName,
    required this.playmateName,
    required this.memberCount,
  });

  final String skuName;
  final String playmateName;
  final int memberCount;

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
              color: Color(0xFFD2DDDD),
              fontSize: 13,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        if (hasPlaymate) ...[
          if (skuName.isNotEmpty)
            const Text(
              '·',
              style: TextStyle(
                color: OriginColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.person_outline_rounded,
                size: 14,
                color: TwitchDiscoveryColors.violetText,
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  '陪玩 $playmateName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: TwitchDiscoveryColors.violetText,
                    fontSize: 12.5,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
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
                fontSize: 13,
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
    final isPrimaryCta =
        highlightPrice ||
        inService ||
        actionText == '去验收' ||
        actionText == '去评价' ||
        actionText == '进入订单房';
    final useVioletCta = inService || actionText == '进入订单房';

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
                            ? OriginColors.signal
                            : Colors.white,
                        fontSize: 20,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    TextSpan(
                      text: ' $currency',
                      style: TextStyle(
                        color: highlightPrice
                            ? OriginColors.signal.withValues(alpha: .85)
                            : OriginColors.secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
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
                    fontSize: 11,
                    height: 1.15,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (isPrimaryCta)
          FilledButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.chevron_right_rounded, size: 17),
            iconAlignment: IconAlignment.end,
            label: Text(actionText),
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 40),
              backgroundColor: useVioletCta
                  ? TwitchDiscoveryColors.violet
                  : OriginColors.signal,
              foregroundColor: useVioletCta
                  ? Colors.white
                  : OriginColors.bgDeep,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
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
              minimumSize: const Size(48, 40),
              foregroundColor: OriginColors.text,
              backgroundColor: const Color(0xFF1D2836),
              side: const BorderSide(color: Color(0xFF334357)),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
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
