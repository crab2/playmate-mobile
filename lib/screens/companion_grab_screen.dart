import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/companion_workspace_models.dart';
import '../core/theme.dart';
import '../widgets/companion_ui.dart';
import '../widgets/origin_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'voice_room_screen.dart';

class CompanionGrabScreen extends StatelessWidget {
  const CompanionGrabScreen({super.key, required this.onSwitchTab});

  final ValueChanged<int> onSwitchTab;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final interviews = state.companionWorkOrders
        .where(
          (order) => state.orderStage(order) == CompanionOrderStage.interview,
        )
        .toList();
    final publicOrders = state.companionWorkOrders
        .where(
          (order) => state.orderStage(order) == CompanionOrderStage.publicPool,
        )
        .toList();

    return AppBackdrop(
      scene: BackdropScene.find,
      child: SingleChildScrollView(
        key: const PageStorageKey('companion-grab-scroll'),
        padding: companionPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CompanionPageHeader(title: '抢单', subtitle: '查看实时邀约与公共订单'),
            TwitchCard(
              backgroundColor: TwitchDiscoveryColors.cardGlass,
              borderColor: state.acceptingPublicOrders
                  ? accent.withValues(alpha: .55)
                  : TwitchDiscoveryColors.pillBorder,
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: accent.withValues(alpha: .42)),
                    ),
                    child: Icon(Icons.bolt_rounded, color: accent, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '接实时单（公共单池）',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          '只展示客服审核通过的玩家订单',
                          style: TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    key: const Key('public-orders-switch'),
                    value: state.acceptingPublicOrders,
                    onChanged: state.setAcceptingPublicOrders,
                  ),
                ],
              ),
            ),
            CompanionSectionTitle(title: '面试邀约', count: interviews.length),
            if (interviews.isEmpty)
              const CompanionEmptyState(label: '暂无新的面试邀约')
            else
              ...interviews.map(
                (order) => CompanionOrderCard(
                  key: Key('interview-card-${order.id}'),
                  order: order,
                  statusLabel: '面试',
                  statusColor: TwitchDiscoveryColors.violetText,
                  primaryLabel: '接受并进语音',
                  onPrimary: () {
                    final accepted = state.acceptInterview(order);
                    if (!accepted) {
                      showOriginMessage(context, '该面试邀约已失效');
                      return;
                    }
                    pushScreen(context, const VoiceRoomScreen());
                  },
                ),
              ),
            CompanionSectionTitle(title: '公共单池', count: publicOrders.length),
            if (!state.acceptingPublicOrders)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TwitchNoticeBanner(
                  message: '接单已关闭，开启后即可抢公共订单。',
                  tone: OriginColors.warning,
                  icon: Icons.pause_circle_outline_rounded,
                  actionLabel: '开启',
                  onAction: () => state.setAcceptingPublicOrders(true),
                ),
              ),
            if (publicOrders.isEmpty)
              CompanionEmptyState(
                label: state.acceptingPublicOrders ? '当前没有可抢订单' : '公共单池已暂停',
              )
            else
              ...publicOrders.map(
                (order) => CompanionOrderCard(
                  key: Key('public-order-card-${order.id}'),
                  order: order,
                  statusLabel: order.statusLabel ?? '客服已审',
                  statusColor: OriginColors.info,
                  secondaryLabel: '详情',
                  onSecondary: () => _showOrderDetails(context, order),
                  primaryLabel: state.acceptingPublicOrders ? '抢单' : '接单已关闭',
                  onPrimary: state.acceptingPublicOrders
                      ? () {
                          final claimed = state.claimCompanionOrder(order);
                          showOriginMessage(
                            context,
                            claimed ? '抢单成功，订单已进入待接单' : '该订单已被其他陪玩抢走',
                          );
                        }
                      : null,
                ),
              ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => onSwitchTab(1),
                icon: const Icon(Icons.assignment_rounded),
                label: const Text('查看我的履约'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showOrderDetails(
    BuildContext context,
    CompanionWorkOrder order,
  ) {
    return showTwitchModalSheet<void>(
      context,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '订单详情',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              TwitchCard(
                backgroundColor: TwitchDiscoveryColors.pillBg,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Column(
                  children: [
                    TwitchInfoRow(
                      label: '玩家',
                      value: order.playerName,
                      showDivider: true,
                    ),
                    TwitchInfoRow(
                      label: '服务',
                      value: order.serviceName,
                      showDivider: true,
                    ),
                    TwitchInfoRow(
                      label: '时间',
                      value: order.schedule,
                      showDivider: true,
                    ),
                    TwitchInfoRow(
                      label: '报酬',
                      value: '${order.amount} 猫粮',
                      valueColor: CompanionColors.accent,
                      showDivider: true,
                    ),
                    TwitchInfoRow(label: '需求', value: order.note),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '订单已通过客服审核，玩家须本人参与，服务过程请遵守平台履约规则。',
                style: TextStyle(color: OriginColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
