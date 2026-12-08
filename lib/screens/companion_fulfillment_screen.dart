import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/companion_workspace_models.dart';
import '../core/theme.dart';
import '../widgets/companion_ui.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'voice_room_screen.dart';

class CompanionFulfillmentScreen extends StatefulWidget {
  const CompanionFulfillmentScreen({super.key, required this.onSwitchTab});

  final ValueChanged<int> onSwitchTab;

  @override
  State<CompanionFulfillmentScreen> createState() =>
      _CompanionFulfillmentScreenState();
}

class _CompanionFulfillmentScreenState
    extends State<CompanionFulfillmentScreen> {
  int _filterIndex = 0;

  static const _stages = [
    CompanionOrderStage.waiting,
    CompanionOrderStage.inProgress,
    CompanionOrderStage.completed,
  ];

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final stage = _stages[_filterIndex];
    final orders = state.companionWorkOrders
        .where((order) => state.orderStage(order) == stage)
        .toList();

    return AppBackdrop(
      scene: BackdropScene.orders,
      phaseIndex: _filterIndex,
      child: SingleChildScrollView(
        key: const PageStorageKey('companion-fulfillment-scroll'),
        padding: companionPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CompanionPageHeader(
              title: '履约',
              subtitle: '按订单阶段处理确认、服务和历史记录',
            ),
            CompanionSegmentedControl(
              labels: const ['待接单', '履约中', '履约记录'],
              index: _filterIndex,
              onChanged: (index) => setState(() => _filterIndex = index),
            ),
            CompanionSectionTitle(
              title: switch (stage) {
                CompanionOrderStage.waiting => '待确认订单',
                CompanionOrderStage.inProgress => '正在履约',
                CompanionOrderStage.completed => '已完成订单',
                _ => '',
              },
              count: orders.length,
            ),
            if (orders.isEmpty)
              CompanionEmptyState(
                label: switch (stage) {
                  CompanionOrderStage.waiting => '暂无待接单订单',
                  CompanionOrderStage.inProgress => '暂无履约中订单',
                  CompanionOrderStage.completed => '暂无履约记录',
                  _ => '暂无订单',
                },
              )
            else
              ...orders.map((order) => _buildOrder(context, state, order)),
            if (stage == CompanionOrderStage.waiting) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => widget.onSwitchTab(0),
                  icon: const Icon(Icons.bolt_rounded),
                  label: const Text('去公共单池看看'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOrder(
    BuildContext context,
    ClubState state,
    CompanionWorkOrder order,
  ) {
    final stage = state.orderStage(order);
    return switch (stage) {
      CompanionOrderStage.waiting => CompanionOrderCard(
        order: order,
        statusLabel: order.id == 'waiting-payment' ? '待玩家支付' : '待接单',
        statusColor: OriginColors.warning,
        secondaryLabel: '联系玩家',
        onSecondary: () =>
            showOriginMessage(context, '已为你打开与 ${order.playerName} 的会话'),
        primaryLabel: order.id == 'waiting-payment' ? null : '确认接单',
        onPrimary: order.id == 'waiting-payment'
            ? null
            : () {
                state.startCompanionOrder(order);
                showOriginMessage(context, '已确认接单，订单进入履约中');
              },
      ),
      CompanionOrderStage.inProgress => CompanionOrderCard(
        order: order,
        statusLabel: order.statusLabel ?? '服务中',
        statusColor: TwitchDiscoveryColors.violetText,
        secondaryLabel: '完成服务',
        onSecondary: () => _confirmCompletion(context, state, order),
        primaryLabel: '进入订单语音',
        onPrimary: () {
          state.startCompanionOrderVoice(order);
          pushScreen(context, const VoiceRoomScreen());
        },
      ),
      CompanionOrderStage.completed => CompanionOrderCard(
        order: order,
        statusLabel: '已完成',
        statusColor: OriginColors.success,
        secondaryLabel: '查看详情',
        onSecondary: () => showOriginMessage(context, '履约记录 ${order.number}'),
      ),
      _ => const SizedBox.shrink(),
    };
  }

  Future<void> _confirmCompletion(
    BuildContext context,
    ClubState state,
    CompanionWorkOrder order,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认完成服务'),
        content: Text('确认已完成 ${order.playerName} 的 ${order.serviceName}？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认完成'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    state.completeCompanionOrder(order);
    showOriginMessage(context, '履约已完成，收入将进入确认流程');
  }
}
