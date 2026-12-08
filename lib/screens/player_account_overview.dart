import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/wallet/wallet_repository.dart';
import '../widgets/origin_ui.dart';
import '../widgets/profile_read_result.dart';
import '../widgets/profile_ui.dart';
import '../widgets/twitch_discovery_ui.dart';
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
    const gold = Color(0xFFE9C781);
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
              onRetry: () => setState(() {
                _profile = state.readPlayerProfile();
              }),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xDC2B241A), Color(0xDC151922)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: const Color(0xFF6B5A3E)),
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x22E9C781),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AssetHeader(
                    title: '会员等级',
                    icon: Icons.workspace_premium_outlined,
                    tint: gold,
                    action: '权益详情',
                    onTap: () => pushScreen(
                      context,
                      BenefitsScreen(
                        initial: _member,
                        owner: state.currentUser,
                      ),
                    ),
                  ),
                  ProfileReadResult(
                    future: _member,
                    onRetry: () => setState(() {
                      _member = _readMember();
                    }),
                    builder: (member) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          member.level.isEmpty ? '暂无等级名称' : member.level,
                          style: const TextStyle(
                            fontSize: 23,
                            color: gold,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 8,
                          children: [
                            Text(
                              '成长值 ${MemberBenefits.points(member.growthFen)}${member.thresholdFen.isEmpty ? '' : ' / ${MemberBenefits.points(member.thresholdFen)}'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: OriginColors.secondary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            if (member.nextLevel.isNotEmpty ||
                                member.growthFen.isNotEmpty)
                              Text(
                                member.nextLevel.isNotEmpty
                                    ? '下一级 · ${member.nextLevel}'
                                    : '已达最高等级',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: gold,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                        if (member.progress case final progress?) ...[
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: progress,
                            minHeight: 5,
                            color: gold,
                            backgroundColor: const Color(0xFF473E30),
                            borderRadius: BorderRadius.circular(3),
                            semanticsLabel: '会员成长进度',
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.cardGlass,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: OriginColors.signal.withValues(alpha: .35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AssetHeader(
                    title: '账户余额',
                    icon: Icons.account_balance_wallet_outlined,
                    tint: OriginColors.signal,
                    action: '充值',
                    onTap: () => pushScreen(context, const RechargeScreen()),
                  ),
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
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.cardGlass,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: TwitchDiscoveryColors.pillBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AssetHeader(
                    title: '我的会员卡',
                    icon: Icons.credit_card_rounded,
                    tint: TwitchDiscoveryColors.violetText,
                    action: '全部',
                    onTap: () => pushScreen(context, const MemberCardsScreen()),
                  ),
                  ProfileReadResult(
                    future: _cards,
                    onRetry: () => setState(() {
                      _cards = _readCards();
                    }),
                    builder: (cards) => cards.deck.isEmpty
                        ? const Text(
                            '暂无已购会员卡',
                            style: TextStyle(color: OriginColors.secondary),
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
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: TwitchDiscoveryColors.cardGlass,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: TwitchDiscoveryColors.pillBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: ProfileMenuAction(
                icon: Icons.receipt_long_outlined,
                title: '账户记录',
                subtitle: '查看充值、消费与退款明细',
                isLast: true,
                onTap: () => pushScreen(context, const WalletHistoryScreen()),
              ),
            ),
            widget.footer,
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
  });

  final String title, action;
  final IconData icon;
  final VoidCallback onTap;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final color = tint ?? Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: OriginColors.text,
            ),
          ),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: color,
            padding: const EdgeInsets.symmetric(horizontal: 6),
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
            color: Colors.white,
            fontSize: 30,
            fontWeight: FontWeight.w900,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          children: [
            TextSpan(
              text: '  ${state.playerCurrencyName}',
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      if (rate.isNotEmpty)
        Text(rate, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
