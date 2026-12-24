import 'package:flutter/material.dart';
import 'player_library_screen.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/auth/auth_models.dart';
import '../features/wallet/wallet_repository.dart';
import '../widgets/member_level_detail_widgets.dart';
import '../widgets/member_level_widgets.dart';
import '../widgets/origin_ui.dart';
import '../widgets/profile_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'auth_gate.dart';
import 'purchase_revoke_screen.dart';

class BenefitsScreen extends StatelessWidget {
  const BenefitsScreen({super.key, this.initial, this.owner});
  final Future<MemberBenefits>? initial;
  final CurrentAccount? owner;

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    return DetailScaffold(
      title: '权益详情',
      scene: BackdropScene.profile,
      body: SignedInGate(
        title: '权益详情',
        subtitle: '查看本人会员权益',
        safeTop: false,
        transparentBackdrop: true,
        child: ListView(
          padding: pagePadding,
          children: [
            _MembershipPanel(
              key: ObjectKey(state.currentUser),
              wallet: state.wallet,
              initial: owner == state.currentUser ? initial : null,
            ),
            if (state.isLive)
              ProfileMenuAction(
                icon: Icons.receipt_long_outlined,
                title: '购买退款进度',
                subtitle: '查看已提交的购买撤销申请',
                onTap: () => openPlayerLibrary(context, LibraryTab.refunds),
              ),
            if (!state.isLive) ...[
              const TwitchSectionHeader(
                title: '消费账户',
                accent: OriginColors.accent,
              ),
              Container(
                decoration: BoxDecoration(
                  color: OriginColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: TwitchDiscoveryColors.pillBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: ProfileMenuAction(
                  icon: Icons.undo_rounded,
                  title: '撤销未使用购买',
                  subtitle: '查看适用条件与申请进度（演示）',
                  onTap: () =>
                      pushScreen(context, const PurchaseRevokeScreen()),
                  isLast: true,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MembershipPanel extends StatefulWidget {
  const _MembershipPanel({super.key, required this.wallet, this.initial});
  final Future<MemberBenefits>? initial;
  final WalletRepository? wallet;

  @override
  State<_MembershipPanel> createState() => _MembershipPanelState();
}

class _MembershipPanelState extends State<_MembershipPanel> {
  late Future<MemberBenefits> future = widget.initial ?? _read();

  @override
  void didUpdateWidget(covariant _MembershipPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initial != oldWidget.initial ||
        widget.wallet != oldWidget.wallet) {
      future = widget.initial ?? _read();
    }
  }

  Future<MemberBenefits> _read() =>
      widget.wallet?.memberBenefits() ?? Future.value(MemberBenefits.demo);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MemberBenefits>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return TwitchEmptyState(
            icon: Icons.workspace_premium_outlined,
            title: '会员权益加载失败',
            subtitle: '${snapshot.error}',
            accent: OriginColors.danger,
            actionLabel: '重试',
            onAction: () => setState(() {
              future = _read();
            }),
          );
        }
        final member = snapshot.requireData;
        final nextLevel = member.nextLevelDetail;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MemberMilestoneCard(member: member),
            const SizedBox(height: 12),
            if (nextLevel != null)
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 520) {
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: CurrentLevelChamberCard(member: member),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: NextLevelChamberCard(
                              current: member,
                              nextLevel: nextLevel,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CurrentLevelChamberCard(member: member),
                      const SizedBox(height: 12),
                      NextLevelChamberCard(
                        current: member,
                        nextLevel: nextLevel,
                      ),
                    ],
                  );
                },
              )
            else
              CurrentLevelChamberCard(member: member),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: MemberLevelColors.surfaceBase.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: OriginColors.border),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: MemberLevelColors.gold,
                    ),
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '订单完成或赠礼后自动累计成长值，每消费 1 元本金计 1 点',
                      style: TextStyle(
                        color: OriginColors.muted,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
