import 'dart:async';

import 'package:flutter/material.dart';
import '../features/discovery/catalog_mappers.dart';
import 'service_detail_screen.dart';
import 'package:flutter/services.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/orders/order_service_timing.dart';
import '../features/orders/order_status_style.dart';
import '../widgets/order_matching_effects.dart';
import '../widgets/order_room_entry_button.dart';
import '../widgets/order_service_completion_dialog.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'after_sale_screen.dart';
import 'audition_screen.dart';
import 'payment_screen.dart';
import 'voice_room_screen.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.order,
    this.openAudition = false,
  });
  final ClubOrder order;
  final bool openAudition;
  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen>
    with WidgetsBindingObserver {
  Timer? poll;
  bool refreshing = false;

  Future<void> _refreshQuietly() async {
    if (!mounted || refreshing || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final state = ClubScope.of(context);
    if (!state.isLive) return;
    refreshing = true;
    try {
      await state.refreshOrder(widget.order.id);
    } catch (_) {
      // Keep the last authoritative order during transient disconnections.
    } finally {
      refreshing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) _refreshQuietly();
  }

  @override
  void dispose() {
    poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final state = ClubScope.of(context);
      if (!state.isLive) return;
      poll = Timer.periodic(
        const Duration(seconds: 15),
        (_) => _refreshQuietly(),
      );
      try {
        await state.refreshOrder(widget.order.id);
      } catch (error) {
        if (mounted) showOriginMessage(context, '$error');
      }
      if (!mounted || !widget.openAudition) return;
      final order = state.orderById(widget.order.id) ?? widget.order;
      if (order.isOpenAudition) {
        await pushScreen(context, AuditionScreen(order: order));
      } else if (!order.isPaid && order.isAudition) {
        showOriginMessage(context, '订单已提交，试音房尚未就绪，请下拉刷新后重试进入');
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      _OrderDetailContent(order: widget.order);
}

class _OrderDetailContent extends StatelessWidget {
  const _OrderDetailContent({required this.order});

  final ClubOrder order;

  ClubOrder _resolved(ClubState state) => state.orderById(order.id) ?? order;

  Future<void> _copyOrderNumber(BuildContext context, String number) async {
    await Clipboard.setData(ClipboardData(text: number));
    if (context.mounted) {
      showOriginMessage(context, '订单号已复制');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final order = _resolved(state);
    final paid = !state.isLive && state.paidOrderIds.contains(order.id);
    final accepted = !state.isLive && state.isOrderAccepted(order.id);
    final review = state.orderReviewFor(order.id);
    final effectiveStatus = accepted ? '已完成' : (paid ? '已支付' : order.status);
    final isMatching =
        effectiveStatus == '匹配中' ||
        effectiveStatus == '待抢单' ||
        effectiveStatus == '待派单';
    final displayStatus = isMatching ? '匹配中' : effectiveStatus;
    final effectiveTone = accepted || paid
        ? OrderTone.success
        : (isMatching ? OrderTone.accent : order.tone);
    final currency = order.fundName.isNotEmpty
        ? order.fundName
        : state.playerCurrencyName;
    final currentProgressStep = _currentProgressStep(displayStatus);
    final palette = resolveOrderStatusPalette(
      displayStatus,
      tone: effectiveTone,
    );
    final isCancelled = displayStatus == '已取消';
    final isInService = displayStatus == '服务中';
    final isPendingPay = displayStatus == '待支付';
    final hasRequirementSnapshots =
        order.requirementSnapshots.isNotEmpty ||
        !state.isLive ||
        order.note.isNotEmpty;

    return DetailScaffold(
      title: '订单详情',
      scene: BackdropScene.orders,
      body: OrderMatchingMotionScope(
        active: isMatching,
        child: RefreshIndicator(
          color: palette.fg,
          onRefresh: () async {
            try {
              await state.refreshOrder(order.id);
            } catch (error) {
              if (context.mounted) showOriginMessage(context, '$error');
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 128),
            children: [
              if (isMatching)
                OrderMatchingHeroCard(
                  statusLabel: displayStatus,
                  title: _statusTitle(displayStatus),
                  description:
                      order.description.isNotEmpty &&
                          order.description != '查看订单处理进度。'
                      ? order.description
                      : '正按预约时间和规格条件推送给合适陪玩师。',
                  orderNumber: order.number,
                  onCopyOrderNumber: () =>
                      _copyOrderNumber(context, order.number),
                )
              else
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [palette.heroTop, OriginColors.surface],
                      stops: const [0.0, 0.72],
                    ),
                    border: Border.all(color: palette.border),
                    boxShadow: const [
                      BoxShadow(
                        color: OriginColors.cardShadow,
                        blurRadius: 14,
                        offset: Offset(0, 4),
                      ),
                      BoxShadow(
                        color: OriginColors.cardShadowSoft,
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          OrderStatusBadge(
                            label: displayStatus,
                            tone: effectiveTone,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: InkWell(
                                onTap: () =>
                                    _copyOrderNumber(context, order.number),
                                borderRadius: BorderRadius.circular(6),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 3,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          order.number,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: OriginColors.muted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      const Icon(
                                        Icons.copy_rounded,
                                        size: 14,
                                        color: OriginColors.muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _statusTitle(displayStatus),
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 22,
                          height: 1.24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        review != null
                            ? '本次服务已完成，感谢你的评价。'
                            : accepted
                            ? '验收已完成，现在可以评价本次服务。'
                            : paid
                            ? '支付已确认，陪玩将在开始前与你确认服务安排。'
                            : order.description,
                        style: const TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 13.5,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              _DetailSectionHeader(title: '服务安排', muted: isCancelled),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: OriginColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: OriginColors.border),
                  boxShadow: const [
                    BoxShadow(
                      color: OriginColors.cardShadow,
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DetailInfoRow(
                      icon: Icons.sports_esports_outlined,
                      label: '服务',
                      value: order.serviceName,
                      showDivider: true,
                    ),
                    _DetailInfoRow(
                      icon: Icons.verified_user_outlined,
                      label: '规格',
                      value: order.skuName,
                      showDivider: true,
                    ),
                    _DetailInfoRow(
                      icon: Icons.schedule_rounded,
                      label: '预约',
                      value: order.appointment,
                      showDivider: true,
                    ),
                    _DetailInfoRow(
                      icon: Icons.person_outline_rounded,
                      label: '陪玩',
                      valueLeading: order.playmateName.isEmpty && isMatching
                          ? const OrderMatchingInlinePulseDot()
                          : order.playmateName.isNotEmpty && isInService
                          ? Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: OriginColors.info,
                                shape: BoxShape.circle,
                              ),
                            )
                          : null,
                      valueColor: order.playmateName.isEmpty && isMatching
                          ? OriginColors.accent
                          : (order.playmateName.isEmpty && isCancelled
                                ? OriginColors.muted
                                : null),
                      value: order.playmateName.isNotEmpty
                          ? order.playmateName
                          : (isMatching ? '正在匹配' : '待确认'),
                      showDivider:
                          order.serviceTiming != null &&
                          order.serviceTiming!.status !=
                              OrderServiceTimingStatus.notStarted,
                    ),
                    if (order.serviceTiming case final timing?
                        when timing.status !=
                            OrderServiceTimingStatus.notStarted)
                      _ServiceElapsedRow(timing: timing),
                    if (order.team.length > 1) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 10),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final member in order.team)
                              TagPill(label: member.name, active: true),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              _DetailSectionHeader(title: '报价信息', muted: isCancelled),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: OriginColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isPendingPay ? palette.border : OriginColors.border,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: OriginColors.cardShadow,
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            order.isPaid || order.canPay
                                ? '最终报价'
                                : order.isOpenAudition
                                ? '试音选人'
                                : '预计指导价',
                            style: const TextStyle(
                              color: OriginColors.secondary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        order.isOpenAudition
                            ? const Text(
                                '待选定陪玩',
                                style: TextStyle(
                                  color: OriginColors.infoDeep,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${order.amount}',
                                      style: TextStyle(
                                        color: isCancelled
                                            ? OriginColors.muted
                                            : isPendingPay
                                            ? OriginColors.accent
                                            : OriginColors.text,
                                        fontSize: 26,
                                        fontWeight: FontWeight.w900,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    TextSpan(
                                      text: ' $currency',
                                      style: TextStyle(
                                        color: isCancelled
                                            ? OriginColors.muted
                                            : OriginColors.secondary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: TwitchDiscoveryColors.deckSurface,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        order.isOpenAudition
                            ? '报价说明：试音不扣款，选定陪玩后获取实时报价。'
                            : order.canPay
                            ? '报价说明：请核对当前陪玩及服务规格，最终金额和有效期以服务端报价为准。'
                            : order.isPaid
                            ? '报价说明：已按确认的服务报价支付。'
                            : '报价说明：提交不扣款，陪玩确认后再核对最终报价并支付。',
                        style: const TextStyle(
                          color: OriginColors.muted,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _DetailSectionHeader(title: '处理进度', muted: isCancelled),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
                decoration: BoxDecoration(
                  color: OriginColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: OriginColors.border),
                  boxShadow: const [
                    BoxShadow(
                      color: OriginColors.cardShadow,
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  key: const Key('order-progress-list'),
                  children: _buildProgressItems(
                    order: order,
                    live: state.isLive,
                    effectiveStatus: displayStatus,
                    palette: palette,
                    currentProgressStep: currentProgressStep,
                    matchingPulse: isMatching,
                  ),
                ),
              ),
              if (review != null) ...[
                _DetailSectionHeader(title: '我的评价', muted: isCancelled),
                _ReviewSummary(review: review),
              ],
              if (hasRequirementSnapshots) ...[
                _DetailSectionHeader(title: '需求快照', muted: isCancelled),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: OriginColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: OriginColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (order.requirementSnapshots.isNotEmpty)
                        ...order.requirementSnapshots.map(
                          (item) =>
                              _SnapshotRow(label: item.$1, value: item.$2),
                        )
                      else if (!state.isLive) ...const [
                        _SnapshotRow(label: '玩家昵称', value: '星际旅人'),
                        _SnapshotRow(label: '当前水平', value: '稳定进阶'),
                        _SnapshotRow(
                          label: '训练目标',
                          value: '优化信息收集、转点选择和小队沟通节奏。',
                        ),
                        _SnapshotRow(label: '参与规则', value: '已同意玩家本人全程参与'),
                      ],
                      if (order.note.isNotEmpty)
                        _SnapshotRow(label: '补充说明', value: order.note),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Material(
                color: Colors.transparent,
                child: Ink(
                  decoration: BoxDecoration(
                    color: OriginColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: OriginColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: OriginColors.cardShadow,
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: InkWell(
                    onTap: () =>
                        pushScreen(context, AfterSaleScreen(order: order)),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: OriginColors.infoSoft,
                              border: Border.all(
                                color: OriginColors.infoBorder,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.headset_mic_rounded,
                              color: OriginColors.infoDeep,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  effectiveStatus == '已完成' ||
                                          order.status == '服务中'
                                      ? '查看售后与支持'
                                      : '联系订单客服',
                                  style: const TextStyle(
                                    color: OriginColors.text,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  '遇到服务时长、履约中断或争议问题可快速反馈',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: OriginColors.muted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: OriginColors.muted,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottom: state.isLive
          ? _buildLiveBottomBar(context, state, order)
          : _buildBottomBar(
              context,
              state: state,
              order: order,
              paid: paid,
              accepted: accepted,
              reviewed: review != null,
            ),
    );
  }

  List<Widget> _buildProgressItems({
    required ClubOrder order,
    required bool live,
    required String effectiveStatus,
    required OrderStatusPalette palette,
    required int currentProgressStep,
    required bool matchingPulse,
  }) {
    final isCancelled = effectiveStatus == '已取消';
    final isException = effectiveStatus == '履约异常';
    if (live && order.timeline.isEmpty) {
      return [
        _TimelineItem(
          index: 0,
          title: effectiveStatus,
          description: order.description,
          palette: palette,
          state: isCancelled
              ? _TimelineItemState.cancelled
              : order.isPaid && effectiveStatus == '已完成'
              ? _TimelineItemState.completed
              : _TimelineItemState.current,
          isCurrent: effectiveStatus != '已完成' && !isCancelled,
          isException: isException,
          matchingPulse: matchingPulse,
          last: true,
        ),
      ];
    }
    if (live && order.timeline.isNotEmpty) {
      return [
        for (var index = 0; index < order.timeline.length; index++)
          _TimelineItem(
            index: index,
            title: order.timeline[index].$1,
            description: order.timeline[index].$2,
            palette: palette,
            state: index < order.timeline.length - 1
                ? (isCancelled
                      ? _TimelineItemState.mutedCompleted
                      : _TimelineItemState.completed)
                : isCancelled
                ? _TimelineItemState.cancelled
                : effectiveStatus == '已完成'
                ? _TimelineItemState.completed
                : _TimelineItemState.current,
            isCurrent:
                index == order.timeline.length - 1 &&
                effectiveStatus != '已完成' &&
                !isCancelled,
            isException: isException && index == order.timeline.length - 1,
            matchingPulse: matchingPulse,
            last: index == order.timeline.length - 1,
          ),
      ];
    }
    return List.generate(_orderProgressSteps.length, (index) {
      final step = _orderProgressSteps[index];
      final isCurrent = !isCancelled && index == currentProgressStep;
      final itemState = isCancelled
          ? (index < currentProgressStep
                ? _TimelineItemState.mutedCompleted
                : _TimelineItemState.upcoming)
          : index < currentProgressStep ||
                (effectiveStatus == '已完成' && isCurrent)
          ? _TimelineItemState.completed
          : isCurrent
          ? _TimelineItemState.current
          : _TimelineItemState.upcoming;
      return _TimelineItem(
        index: index,
        title: step.$1,
        description: step.$2,
        palette: palette,
        state: itemState,
        isCurrent: isCurrent,
        isException: isException && isCurrent,
        matchingPulse: matchingPulse,
        last: index == _orderProgressSteps.length - 1,
      );
    });
  }

  Widget? _buildLiveBottomBar(
    BuildContext context,
    ClubState state,
    ClubOrder order,
  ) {
    final primaryActions = <Widget>[];
    final roomActions = <Widget>[];
    final secondaryActions = <Widget>[];
    if (order.statusCode == 90 &&
        order.productId.isNotEmpty &&
        order.customerUserId == state.currentUser?.id &&
        order.purchaseMode == 'DIRECT') {
      secondaryActions.add(
        OutlinedButton.icon(
          icon: const Icon(Icons.replay),
          label: const Text('再约这项服务'),
          onPressed: () => pushScreen(
            context,
            ServiceDetailScreen(
              service: mapCatalogService({
                'id': order.productId,
                'displayName': order.serviceName,
              }),
              initialSkuId: order.skuId.isEmpty ? null : order.skuId,
            ),
          ),
        ),
      );
    }
    if (order.canPay && !order.isOpenAudition) {
      primaryActions.add(
        PrimaryButton(
          label: '确认报价并支付',
          icon: Icons.lock_rounded,
          onPressed: () => pushScreen(context, PaymentScreen(order: order)),
        ),
      );
    }
    for (final entry in const {
      'PAUSE_SERVICE': '暂停服务',
      'RESUME_SERVICE': '申请继续服务',
      'CANCEL_RESUME_SERVICE_REQUEST': '取消继续申请',
    }.entries) {
      if (order.availableActions.contains(entry.key) &&
          order.customerUserId == state.currentUser?.id) {
        secondaryActions.add(
          OutlinedButton(
            onPressed: state.orderBusy
                ? null
                : () => _runOrderAction(
                    context,
                    '确定${entry.value}？',
                    () => state.changeServiceState(order, entry.key),
                  ),
            child: Text(entry.value),
          ),
        );
      }
    }
    if (state.canEndOrderService(order)) {
      primaryActions.add(
        PrimaryButton(
          key: const Key('end-order-service-button'),
          label: '结束服务并评价',
          icon: Icons.fact_check_outlined,
          onPressed: () => showOrderServiceCompletion(
            context,
            state,
            order,
            expired: order.remainingServiceTime == Duration.zero,
          ),
        ),
      );
    }
    if (order.canReview) {
      primaryActions.add(
        PrimaryButton(
          key: const Key('review-order-button'),
          label: order.availableActions.contains('SUBMIT_REVIEW')
              ? '评价本次服务'
              : '确认验收并评价',
          icon: Icons.star_rounded,
          onPressed: () => _openReviewSheet(context, state, order),
        ),
      );
    }
    if (order.isOpenAudition) {
      primaryActions.add(
        PrimaryButton(
          label: '进入试音房',
          icon: Icons.headphones_rounded,
          onPressed: () => pushScreen(context, AuditionScreen(order: order)),
        ),
      );
    } else if (order.canEnterOrderRoom) {
      roomActions.add(
        OrderRoomEntryButton(
          key: const Key('enter-order-room-button'),
          label: '进入订单房',
          icon: Icons.headset_mic_rounded,
          onPressed: () => _enterOrderRoom(context, state, order),
        ),
      );
    }
    if (order.canRematch) {
      if (order.memberCount > 1 && order.team.isNotEmpty) {
        secondaryActions.add(
          PopupMenuButton<String>(
            enabled: !state.orderBusy,
            tooltip: '更换队员',
            color: TwitchDiscoveryColors.cardBg,
            itemBuilder: (_) => [
              for (final member in order.team)
                PopupMenuItem(
                  value: member.id,
                  child: Text('更换 ${member.name}'),
                ),
            ],
            onSelected: (id) => _runOrderAction(
              context,
              '将释放该陪玩名额并重新匹配，确定继续？',
              () => state.rematchRemoteOrder(order, removeCandidateId: id),
            ),
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.pillBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: OriginColors.border),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      '更换陪玩师',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: OriginColors.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(width: 2),
                  Icon(Icons.expand_more_rounded, size: 17),
                ],
              ),
            ),
          ),
        );
      }
      secondaryActions.add(
        SizedBox(
          height: 42,
          child: OutlinedButton(
            onPressed: state.orderBusy
                ? null
                : () => _runOrderAction(
                    context,
                    '将释放当前陪玩并重新匹配，确定继续？',
                    () => state.rematchRemoteOrder(order),
                  ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              backgroundColor: TwitchDiscoveryColors.pillBg,
              foregroundColor: OriginColors.text,
              side: const BorderSide(color: OriginColors.border),
              textStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('重新匹配', maxLines: 1),
          ),
        ),
      );
    }
    if (order.canCancel) {
      secondaryActions.add(
        SizedBox(
          height: 42,
          child: OutlinedButton(
            onPressed: state.orderBusy
                ? null
                : () => _runOrderAction(
                    context,
                    '取消后不可恢复，确定取消该订单？',
                    () => state.cancelRemoteOrder(order),
                  ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              backgroundColor: OriginColors.dangerSoft,
              foregroundColor: OriginColors.danger,
              side: const BorderSide(color: OriginColors.dangerBorder),
              textStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('取消订单', maxLines: 1),
          ),
        ),
      );
    }
    final topActions = [...primaryActions, ...roomActions];
    if (topActions.isEmpty && secondaryActions.isEmpty) return null;

    return TwitchBottomActionBar(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < topActions.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            topActions[i],
          ],
          if (secondaryActions.isNotEmpty) ...[
            if (topActions.isNotEmpty) const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < secondaryActions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: secondaryActions[i]),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _enterOrderRoom(
    BuildContext context,
    ClubState state,
    ClubOrder order,
  ) async {
    try {
      await state.enterPlayerOrderRoom(order);
      if (!context.mounted) return;
      await pushScreen(context, const VoiceRoomScreen());
    } on ApiError catch (error) {
      if (context.mounted) showOriginMessage(context, error.message);
    } catch (_) {
      if (context.mounted) showOriginMessage(context, '订单房暂不可用，请稍后重试');
    }
  }

  Future<void> _runOrderAction(
    BuildContext context,
    String message,
    Future<void> Function() action,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认操作'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('再想想'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await action();
      if (context.mounted) showOriginMessage(context, '操作已完成');
    } on ApiError catch (error) {
      if (context.mounted) showOriginMessage(context, error.message);
    } catch (_) {
      if (context.mounted) showOriginMessage(context, '网络异常，请检查您的网络');
    }
  }

  Widget? _buildBottomBar(
    BuildContext context, {
    required ClubState state,
    required ClubOrder order,
    required bool paid,
    required bool accepted,
    required bool reviewed,
  }) {
    Widget? action;
    if (order.status == '服务中' || order.status == '待开始' || paid) {
      action = OrderRoomEntryButton(
        key: const Key('enter-order-room-button'),
        label: '进入订单语音室',
        icon: Icons.headset_mic_rounded,
        onPressed: () => _enterOrderRoom(context, state, order),
      );
    } else if (order.status == '待支付' && !paid) {
      action = PrimaryButton(
        label: '确认报价并支付',
        icon: Icons.lock_rounded,
        onPressed: () => pushScreen(context, PaymentScreen(order: order)),
      );
    } else if (order.status == '待验收' && !accepted) {
      action = PrimaryButton(
        key: const Key('accept-order-button'),
        label: '确认验收',
        icon: Icons.fact_check_rounded,
        onPressed: () => _confirmAcceptance(context, state),
      );
    } else if (accepted && !reviewed) {
      action = PrimaryButton(
        key: const Key('review-order-button'),
        label: '评价本次服务',
        icon: Icons.star_rounded,
        onPressed: () => _openReviewSheet(context, state, order),
      );
    }
    if (action == null) return null;

    return TwitchBottomActionBar(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: action,
    );
  }

  Future<void> _confirmAcceptance(BuildContext context, ClubState state) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.fact_check_rounded, color: OriginColors.accent),
        title: const Text('确认验收通过？'),
        content: const Text('确认后订单将完成，若服务存在问题，请先联系订单客服。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('暂不验收'),
          ),
          FilledButton(
            key: const Key('confirm-acceptance-button'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认通过'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (state.acceptOrder(order)) {
      showOriginMessage(context, '验收已完成，可以评价本次服务');
    }
  }

  Future<void> _openReviewSheet(
    BuildContext context,
    ClubState state, [
    ClubOrder? target,
  ]) async {
    final current = target ?? order;
    if (state.isLive) {
      await showOrderServiceCompletion(context, state, current, ending: false);
      return;
    }
    final review = await showTwitchModalSheet<OrderReview>(
      context,
      builder: (_) => const _ReviewSheet(),
    );
    if (review == null || !context.mounted) return;
    if (state.submitOrderReview(
      current,
      rating: review.rating,
      comment: review.comment,
    )) {
      showOriginMessage(context, '评价已提交');
    }
  }

  String _statusTitle(String status) => switch (status) {
    '待支付' => '报价等待你的确认',
    '已支付' || '待开始' => '支付成功，等待开始',
    '审核中' || '待客服确认' => '需求正在审核',
    '匹配中' || '待抢单' || '待派单' => '正在匹配中',
    '待接单' => '等待指定陪玩确认',
    '服务中' => '服务正在进行',
    '待验收' => '服务结果等待验收',
    '待完单资料' => '等待陪玩提交完单资料',
    '售后中' => '售后处理中',
    '履约异常' => '履约异常处理中',
    '已取消' => '订单已取消',
    '已完成' => '订单已完成',
    _ => status.isNotEmpty ? status : '订单处理中',
  };

  int _currentProgressStep(String status) => switch (status) {
    '已提交' || '待确认' => 0,
    '审核中' || '待客服确认' => 1,
    '匹配中' || '待抢单' || '待派单' || '陪玩确认中' || '待接单' => 2,
    '待支付' => 3,
    '已支付' || '待开始' => 4,
    '服务中' => 5,
    '待验收' || '待完单资料' || '售后中' || '履约异常' => 6,
    '已完成' || '已取消' => 7,
    _ => 0,
  };
}

const _orderProgressSteps = <(String, String)>[
  ('订单已提交', '需求已提交，本次服务订单已创建'),
  ('客服确认', '客服核对需求、规则和预约档期'),
  ('陪玩确认', '陪玩确认服务内容与预约安排'),
  ('玩家支付', '陪玩确认后，玩家完成最终报价支付'),
  ('支付成功，待开始', '服务安排已锁定，等待陪玩确认开始'),
  ('服务中', '陪玩已确认开始本次服务'),
  ('待验收', '服务已结束，等待玩家验收'),
  ('已完成', '验收完成，订单已结单'),
];

class _DetailSectionHeader extends StatelessWidget {
  const _DetailSectionHeader({required this.title, this.muted = false});

  final String title;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: muted ? OriginColors.borderStrong : OriginColors.accent,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              color: OriginColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.valueLeading,
    this.valueColor,
    this.showDivider = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget? valueLeading;
  final Color? valueColor;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final valueText = Text(
      value,
      textAlign: TextAlign.right,
      style: TextStyle(
        color: valueColor ?? OriginColors.text,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: OriginColors.divider)),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 17, color: OriginColors.muted),
          const SizedBox(width: 9),
          Text(
            label,
            style: const TextStyle(
              color: OriginColors.muted,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: valueLeading == null
                ? valueText
                : Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      valueLeading!,
                      const SizedBox(width: 6),
                      Flexible(child: valueText),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.index,
    required this.title,
    required this.description,
    required this.palette,
    required this.state,
    required this.isCurrent,
    required this.last,
    this.isException = false,
    this.matchingPulse = false,
  });

  final int index;
  final String title;
  final String description;
  final OrderStatusPalette palette;
  final _TimelineItemState state;
  final bool isCurrent;
  final bool last;
  final bool isException;
  final bool matchingPulse;

  @override
  Widget build(BuildContext context) {
    final stateLabel = switch (state) {
      _TimelineItemState.completed => '已完成',
      _TimelineItemState.mutedCompleted => '已记录',
      _TimelineItemState.cancelled => '已取消',
      _TimelineItemState.current => isException ? '异常待处理' : '当前步骤',
      _TimelineItemState.upcoming => '未开始',
    };
    final titleColor = switch (state) {
      _TimelineItemState.completed => OriginColors.text,
      _TimelineItemState.mutedCompleted => OriginColors.secondary,
      _TimelineItemState.cancelled => OriginColors.secondary,
      _TimelineItemState.current => palette.fg,
      _TimelineItemState.upcoming => OriginColors.muted,
    };
    final descriptionColor = switch (state) {
      _TimelineItemState.upcoming => OriginColors.muted.withValues(alpha: .65),
      _TimelineItemState.mutedCompleted ||
      _TimelineItemState.cancelled => OriginColors.muted,
      _ => OriginColors.secondary,
    };

    return Semantics(
      label: '$title，$stateLabel',
      container: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 22,
              child: Column(
                children: [
                  _TimelineMarker(
                    index: index,
                    state: state,
                    palette: palette,
                    isException: isException,
                    pulse: matchingPulse && state == _TimelineItemState.current,
                  ),
                  if (!last)
                    Expanded(
                      child: Container(
                        width: 1.5,
                        color: state == _TimelineItemState.completed
                            ? palette.stepCompleted.withValues(alpha: .42)
                            : OriginColors.divider,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 12 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: state == _TimelineItemState.upcoming
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                        ),
                        if (isCurrent) ...[
                          const SizedBox(width: 8),
                          _CurrentStepLabel(
                            palette: palette,
                            glint: matchingPulse,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        color: descriptionColor,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _TimelineItemState {
  completed,
  mutedCompleted,
  cancelled,
  current,
  upcoming,
}

class _TimelineMarker extends StatelessWidget {
  const _TimelineMarker({
    required this.index,
    required this.state,
    required this.palette,
    this.isException = false,
    this.pulse = false,
  });

  final int index;
  final _TimelineItemState state;
  final OrderStatusPalette palette;
  final bool isException;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final currentDot = isException
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: palette.bg,
              shape: BoxShape.circle,
              border: Border.all(color: palette.fg, width: 1.6),
            ),
            child: Icon(
              Icons.priority_high_rounded,
              size: 11.5,
              color: palette.fg,
            ),
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              color: OriginColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: palette.fg, width: 2.0),
            ),
            child: Center(
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: palette.dot,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          );
    return SizedBox(
      key: Key('order-progress-step-$index-${state.name}'),
      width: 18,
      height: 18,
      child: switch (state) {
        _TimelineItemState.completed => DecoratedBox(
          decoration: BoxDecoration(
            color: palette.stepCompleted,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.check_rounded,
            size: 12.5,
            color: Colors.white,
          ),
        ),
        _TimelineItemState.mutedCompleted => DecoratedBox(
          decoration: BoxDecoration(
            color: OriginColors.raised,
            shape: BoxShape.circle,
            border: Border.all(color: OriginColors.borderInput),
          ),
          child: const Icon(
            Icons.check_rounded,
            size: 11.5,
            color: OriginColors.secondary,
          ),
        ),
        _TimelineItemState.cancelled => DecoratedBox(
          decoration: BoxDecoration(
            color: OriginColors.raised,
            shape: BoxShape.circle,
            border: Border.all(color: OriginColors.borderStrong),
          ),
          child: const Icon(
            Icons.close_rounded,
            size: 11.5,
            color: OriginColors.secondary,
          ),
        ),
        _TimelineItemState.current =>
          pulse
              ? OrderMatchingTimelinePulseRing(child: currentDot)
              : currentDot,
        _TimelineItemState.upcoming => Center(
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: OriginColors.raised,
              shape: BoxShape.circle,
              border: Border.all(color: OriginColors.borderInput),
            ),
          ),
        ),
      },
    );
  }
}

class _CurrentStepLabel extends StatelessWidget {
  const _CurrentStepLabel({required this.palette, this.glint = false});

  final OrderStatusPalette palette;
  final bool glint;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      key: const Key('order-progress-current-label'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: palette.bg,
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        '当前',
        style: TextStyle(
          color: palette.fg,
          fontSize: 10.5,
          height: 1.1,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    if (!glint) return badge;
    return OrderMatchingGlintSurface(borderRadius: 5, child: badge);
  }
}

class _SnapshotRow extends StatelessWidget {
  const _SnapshotRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 76,
            child: Text(
              label,
              style: const TextStyle(
                color: OriginColors.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceElapsedRow extends StatefulWidget {
  const _ServiceElapsedRow({required this.timing});

  final OrderServiceTiming timing;

  @override
  State<_ServiceElapsedRow> createState() => _ServiceElapsedRowState();
}

class _ServiceElapsedRowState extends State<_ServiceElapsedRow> {
  Timer? _ticker;

  void _syncTicker() {
    _ticker?.cancel();
    final timing = widget.timing;
    final running = timing.status == OrderServiceTimingStatus.running;
    _ticker = running && timing.elapsedSeconds != null
        ? Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}))
        : null;
  }

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _ServiceElapsedRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.timing != oldWidget.timing) _syncTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = widget.timing.elapsed;
    return _DetailInfoRow(
      key: const Key('order-service-elapsed'),
      icon: Icons.timelapse_rounded,
      label: widget.timing.status == OrderServiceTimingStatus.paused
          ? '已服务（已暂停）'
          : '已服务',
      value: elapsed == null ? '时长未记录' : formatServiceElapsed(elapsed),
    );
  }
}

class _ReviewSummary extends StatelessWidget {
  const _ReviewSummary({required this.review});

  final OrderReview review;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('order-review-summary'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: OriginColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: OriginColors.warningBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ...List.generate(5, (index) {
                final filled = index < review.rating;
                return Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: Icon(
                    filled ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 22,
                    color: filled
                        ? OriginColors.warning
                        : OriginColors.borderStrong,
                  ),
                );
              }),
              const Spacer(),
              Text(
                '${review.rating}.0',
                style: const TextStyle(
                  color: OriginColors.warning,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.deckSurface,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                review.comment,
                style: const TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet();

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  final _commentController = TextEditingController();
  int _rating = 0;

  static const _ratingHints = {
    1: '很不满意',
    2: '较不满意',
    3: '体验一般',
    4: '比较满意',
    5: '非常满意',
  };

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '评价本次服务',
              style: TextStyle(
                color: OriginColors.text,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              '你的反馈将帮助陪玩持续改进服务。',
              style: TextStyle(color: OriginColors.secondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text(
                  '服务评分',
                  style: TextStyle(
                    color: OriginColors.text,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                if (_rating > 0)
                  Text(
                    _ratingHints[_rating] ?? '',
                    style: const TextStyle(
                      color: OriginColors.warning,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.pillBg,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: TwitchDiscoveryColors.pillBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(5, (index) {
                  final value = index + 1;
                  final selected = value <= _rating;
                  return IconButton(
                    key: Key('review-rating-$value'),
                    tooltip: '$value 星',
                    onPressed: () => setState(() => _rating = value),
                    icon: Icon(
                      selected
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 34,
                      color: selected
                          ? OriginColors.warning
                          : OriginColors.borderStrong,
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('review-comment-field'),
              controller: _commentController,
              minLines: 3,
              maxLines: 5,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: '补充评价（选填）',
                hintText: '说说本次服务体验',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              key: const Key('submit-review-button'),
              label: _rating == 0 ? '请选择评分' : '提交评价',
              icon: Icons.send_rounded,
              onPressed: _rating == 0
                  ? null
                  : () => Navigator.pop(
                      context,
                      OrderReview(
                        rating: _rating,
                        comment: _commentController.text,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
