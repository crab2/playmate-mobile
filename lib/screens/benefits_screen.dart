import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/auth/auth_models.dart';
import '../features/wallet/wallet_repository.dart';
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
            if (!state.isLive) ...[
              const TwitchSectionHeader(
                title: '消费账户',
                accent: TwitchDiscoveryColors.companionViolet,
              ),
              Container(
                decoration: BoxDecoration(
                  color: TwitchDiscoveryColors.cardGlass,
                  borderRadius: BorderRadius.circular(12),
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
  static const _gold = Color(0xFFE9C781);
  late Future<MemberBenefits> future = widget.initial ?? _read();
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xDC2B241A), Color(0xDC151922)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: const Color(0xFF6B5A3E)),
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x28E9C781),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.workspace_premium_rounded,
                        color: _gold,
                        size: 20,
                      ),
                      const SizedBox(width: 7),
                      const Text(
                        '会员等级',
                        style: TextStyle(
                          color: _gold,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      if (member.badge.isNotEmpty &&
                          member.badge != member.level)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _gold.withValues(alpha: .15),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _gold.withValues(alpha: .48),
                            ),
                          ),
                          child: Text(
                            member.badge,
                            style: const TextStyle(
                              color: _gold,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    member.level.isEmpty ? '暂无等级名称' : member.level,
                    style: const TextStyle(
                      color: _gold,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (member.growthFen.isNotEmpty ||
                      member.nextLevel.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (member.growthFen.isNotEmpty)
                          Text(
                            '成长值 ${MemberBenefits.points(member.growthFen)}${member.thresholdFen.isEmpty ? '' : ' / ${MemberBenefits.points(member.thresholdFen)}'}',
                            style: const TextStyle(
                              color: OriginColors.secondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        if (member.nextLevel.isNotEmpty)
                          Text(
                            '下一等级 · ${member.nextLevel}',
                            style: const TextStyle(
                              color: _gold,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (member.progress case final progress?) ...[
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      color: _gold,
                      backgroundColor: const Color(0xFF473E30),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ],
                ],
              ),
            ),
            TwitchSectionHeader(
              title: '当前权益',
              accent: _gold,
              badgeText: '${member.perks.length} 项',
            ),
            if (member.perks.isEmpty)
              const TwitchEmptyState(
                icon: Icons.auto_awesome_outlined,
                title: '暂无折扣或游戏权益',
                subtitle: '提升会员等级后将自动解锁专属折扣与优先派单权益。',
                accent: _gold,
              )
            else
              TwitchCard(
                backgroundColor: TwitchDiscoveryColors.cardGlass,
                child: Column(
                  children: [
                    for (var i = 0; i < member.perks.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: i < member.perks.length - 1
                            ? const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Color(0xFF202B38)),
                                ),
                              )
                            : null,
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: _gold.withValues(alpha: .14),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _gold.withValues(alpha: .42),
                                ),
                              ),
                              child: const Icon(
                                Icons.auto_awesome_rounded,
                                color: _gold,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                member.perks[i],
                                style: const TextStyle(
                                  color: OriginColors.text,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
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
