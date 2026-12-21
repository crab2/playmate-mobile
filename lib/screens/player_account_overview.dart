import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/wallet/member_level_visual.dart';
import '../features/wallet/wallet_repository.dart';
import '../widgets/member_level_icon.dart';
import '../widgets/member_level_widgets.dart';
import '../widgets/origin_ui.dart';
import '../widgets/profile_read_result.dart';
import '../widgets/profile_ui.dart';
import 'benefits_screen.dart';
import 'member_cards_screen.dart';
import 'player_profile_header.dart';
import 'recharge_screen.dart';
import 'wallet_history_screen.dart';

class PlayerAccountOverview extends StatefulWidget {
  const PlayerAccountOverview({
    super.key,
    required this.state,
    required this.footer,
  });

  final ClubState state;
  final Widget footer;

  @override
  State<PlayerAccountOverview> createState() => _PlayerAccountOverviewState();
}

class _PlayerAccountOverviewState extends State<PlayerAccountOverview> {
  ClubState get state => widget.state;
  late var _profile = state.readPlayerProfile();
  late var _member = _readMember();
  late var _cards = _readCards();
  late var _wallet = state.isLive ? state.readPlayerWallet() : null;

  Future<MemberBenefits> _readMember() =>
      state.wallet?.memberBenefits() ?? Future.value(MemberBenefits.demo);

  Future<MemberCardOverview> _readCards() =>
      state.wallet?.memberCardOverview() ??
      Future.value(const MemberCardOverview(0, []));

  Future<void> _refresh() async {
    setState(() {
      _profile = state.readPlayerProfile();
      _member = _readMember();
      _cards = _readCards();
      if (state.isLive) _wallet = state.readPlayerWallet(refresh: true);
    });
    // Individual sections present their own errors and retry actions.
    try {
      await Future.wait<Object>([_profile, _member, _cards, ?_wallet]);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: SingleChildScrollView(
        key: const PageStorageKey('profile-scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PlayerProfileHeader(
              profile: _profile,
              member: _member,
              onRetry: () => setState(() {
                _profile = state.readPlayerProfile();
              }),
            ),
            const SizedBox(height: 18),
            _MemberTierOverviewCard(
              memberFuture: _member,
              onRetry: () => setState(() {
                _member = _readMember();
              }),
              onOpenDetails: () => pushScreen(
                context,
                BenefitsScreen(initial: _member, owner: state.currentUser),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 22, 2, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 16.5,
                        color: OriginColors.accent,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          '账户余额',
                          style: TextStyle(
                            color: OriginColors.secondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Material(
                        color: OriginColors.signal,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          onTap: () =>
                              pushScreen(context, const RechargeScreen()),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            height: 30,
                            padding: const EdgeInsets.only(left: 12, right: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: OriginColors.limeBorder,
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '充值',
                                  style: TextStyle(
                                    color: OriginColors.ink,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                SizedBox(width: 1),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 15,
                                  color: OriginColors.ink,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_wallet case final future?)
                    ProfileReadResult(
                      future: future,
                      onRetry: () => setState(() {
                        _wallet = state.readPlayerWallet(refresh: true);
                      }),
                      builder: (wallet) =>
                          _Balance(state: state, rate: wallet.displayText),
                    )
                  else
                    _Balance(state: state),
                ],
              ),
            ),
            const Divider(
              height: 1,
              thickness: 0.9,
              color: Color(0xFFE3E8EF),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 14, 2, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AssetHeader(
                    title: '我的会员卡',
                    icon: Icons.credit_card_rounded,
                    tint: OriginColors.info,
                    actionTint: OriginColors.infoDeep,
                    action: '全部',
                    onTap: () => pushScreen(context, const MemberCardsScreen()),
                  ),
                  const SizedBox(height: 4),
                  ProfileReadResult(
                    future: _cards,
                    onRetry: () => setState(() {
                      _cards = _readCards();
                    }),
                    builder: (cards) => cards.deck.isEmpty
                        ? const Text(
                            '暂无已购会员卡',
                            style: TextStyle(
                              color: OriginColors.muted,
                              fontSize: 13,
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MemberCardSummary(
                                card: cards.deck.first,
                                currency: state.playerCurrencyName,
                              ),
                              if (cards.total > 1)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    '共 ${cards.total} 张会员卡',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
            const Divider(
              height: 1,
              thickness: 0.9,
              color: Color(0xFFE3E8EF),
            ),
            ProfileMenuAction(
              icon: Icons.receipt_long_outlined,
              title: '账户记录',
              subtitle: '查看充值、消费与退款明细',
              flat: true,
              isLast: true,
              onTap: () => pushScreen(context, const WalletHistoryScreen()),
            ),
            const Divider(
              height: 1,
              thickness: 0.9,
              color: Color(0xFFE3E8EF),
            ),
            widget.footer,
          ],
        ),
      ),
    );
  }
}

/// 会员等级概览卡片，对齐 PC 端 `.member-asset-tier` 结构与视觉层次。
class _MemberTierOverviewCard extends StatelessWidget {
  const _MemberTierOverviewCard({
    required this.memberFuture,
    required this.onRetry,
    required this.onOpenDetails,
  });

  final Future<MemberBenefits> memberFuture;
  final VoidCallback onRetry;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [MemberLevelColors.cardTopBg, MemberLevelColors.cardBottomBg],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border.all(color: MemberLevelColors.goldBorder),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22D4B16E),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topRight,
                  radius: 1.15,
                  colors: [
                    MemberLevelColors.gold.withValues(alpha: 0.16),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          const Positioned.fill(child: TierAmbientArt()),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    MemberLevelColors.gold.withValues(alpha: 0.45),
                    MemberLevelColors.goldBright.withValues(alpha: 0.72),
                    MemberLevelColors.gold.withValues(alpha: 0.45),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: MemberLevelColors.goldFill,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: MemberLevelColors.goldBorder),
                      ),
                      child: const MemberCrownGlyph(
                        color: MemberLevelColors.gold,
                        size: 13,
                      ),
                    ),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        '会员等级',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: OriginColors.text,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: MemberLevelColors.goldText,
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                      ),
                      onPressed: onOpenDetails,
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '权益详情',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(Icons.chevron_right_rounded, size: 15),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ProfileReadResult(
                  future: memberFuture,
                  onRetry: onRetry,
                  builder: (member) => _MemberTierOverviewBody(member: member),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberTierOverviewBody extends StatelessWidget {
  const _MemberTierOverviewBody({required this.member});

  final MemberBenefits member;

  @override
  Widget build(BuildContext context) {
    final palette = deriveMemberMetallicPalette(
      member.badgeColor,
      member.levelCode,
    );
    final levelName = member.level.isEmpty ? '普通用户' : member.level;
    final discountLabel = member.discountLabel;
    final hasPriority = member.dispatchPriority > 0;
    final hasNext = member.nextLevel.isNotEmpty;
    final hasContacts =
        member.customerQrImage != null || member.managerQrImage != null;
    final progressValue =
        member.progress ?? (member.isMaxLevel ? 1.0 : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            MemberLevelIcon(
              palette: palette,
              levelCode: member.levelCode,
              levelRank: member.levelRank,
              tierIndex: member.tierIndex,
              paidLevelCount: member.paidLevelCount,
              isMaxLevel: member.isMaxLevel,
              size: 50,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Wrap(
                spacing: 7,
                runSpacing: 5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    levelName,
                    style: const TextStyle(
                      fontSize: 19,
                      height: 1.25,
                      color: MemberLevelColors.goldText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (discountLabel != null)
                    _OverviewPerkPill(label: discountLabel),
                  if (hasPriority)
                    const _OverviewPerkPill(label: '优先派单', leaf: true),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              '成长值 ${MemberBenefits.points(member.growthFen)}${member.thresholdFen.isEmpty ? '' : ' / ${MemberBenefits.points(member.thresholdFen)}'}',
              style: const TextStyle(
                fontSize: 12,
                color: OriginColors.secondary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            if (hasNext || member.growthFen.isNotEmpty)
              Text(
                hasNext
                    ? (member.thresholdFen.isNotEmpty
                          ? '距${member.nextLevel}还差 ${MemberBenefits.growthGap(member.thresholdFen, member.growthFen)} 点 · ${member.percentLabel}'
                          : '下一级 · ${member.nextLevel}')
                    : '已达最高等级',
                style: const TextStyle(
                  fontSize: 12,
                  color: MemberLevelColors.goldText,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
        if (progressValue != null) ...[
          const SizedBox(height: 6),
          MemberGrowthProgressBar(
            value: progressValue,
            hasMinimalProgress: member.hasMinimalProgress,
            height: 8,
            semanticsLabel: '升级进度',
          ),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.only(top: 8),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: MemberLevelColors.rule)),
          ),
          child: hasContacts
              ? Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (member.customerQrImage case final customerQr?)
                      _OverviewContactLink(
                        icon: Icons.headset_mic_outlined,
                        label: '专属客服',
                        onTap: () => showMemberQrDialog(context, customerQr),
                      ),
                    if (member.customerQrImage != null &&
                        member.managerQrImage != null)
                      Container(
                        width: 1,
                        height: 12,
                        color: OriginColors.borderStrong,
                      ),
                    if (member.managerQrImage case final managerQr?)
                      _OverviewContactLink(
                        icon: Icons.qr_code_2_rounded,
                        label: '店长之友',
                        onTap: () => showMemberQrDialog(context, managerQr),
                      ),
                  ],
                )
              : const Text(
                  '升级解锁更多尊享权益',
                  style: TextStyle(color: OriginColors.muted, fontSize: 12),
                ),
        ),
      ],
    );
  }
}

class _OverviewPerkPill extends StatelessWidget {
  const _OverviewPerkPill({required this.label, this.leaf = false});

  final String label;
  final bool leaf;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: leaf ? MemberLevelColors.leafFill : MemberLevelColors.goldFill,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: leaf
              ? MemberLevelColors.leafBorder
              : MemberLevelColors.goldBorder,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: leaf ? MemberLevelColors.leaf : MemberLevelColors.goldText,
          fontSize: 11.5,
          height: 1.35,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _OverviewContactLink extends StatelessWidget {
  const _OverviewContactLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: MemberLevelColors.gold),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetHeader extends StatelessWidget {
  const _AssetHeader({
    required this.title,
    required this.icon,
    required this.action,
    required this.onTap,
    this.tint,
    this.actionTint,
  });

  final String title, action;
  final IconData icon;
  final VoidCallback onTap;
  final Color? tint;
  final Color? actionTint;

  @override
  Widget build(BuildContext context) {
    final color = tint ?? Theme.of(context).colorScheme.primary;
    final fg = actionTint ?? color;
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: OriginColors.text,
            ),
          ),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: fg,
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            textStyle: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          onPressed: onTap,
          iconAlignment: IconAlignment.end,
          label: Text(action),
          icon: const Icon(Icons.chevron_right_rounded, size: 16),
        ),
      ],
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance({required this.state, this.rate = ''});

  final ClubState state;
  final String rate;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text.rich(
        TextSpan(
          text: '${state.balance}',
          style: const TextStyle(
            color: OriginColors.text,
            fontSize: 38,
            height: 1.08,
            letterSpacing: -0.6,
            fontWeight: FontWeight.w900,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          children: [
            TextSpan(
              text: '  ${state.playerCurrencyName}',
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 13.5,
                letterSpacing: 0,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      if (rate.isNotEmpty) ...[
        const SizedBox(height: 5),
        Text(
          rate,
          style: const TextStyle(
            color: OriginColors.muted,
            fontSize: 11.5,
            height: 1.4,
          ),
        ),
      ],
    ],
  );
}
