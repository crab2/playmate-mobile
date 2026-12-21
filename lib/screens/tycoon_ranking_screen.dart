import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/ranking/ranking_models.dart';
import '../widgets/origin_ui.dart';
import '../widgets/ranking_art_widgets.dart';
import 'auth_gate.dart';
import 'wallet_detail_screen.dart';

/// 独立的土豪排行榜详情页面（黑金荣耀殿堂视觉），支持日榜 / 周榜 / 总榜切换与充值冲榜入口。
class TycoonRankingScreen extends StatefulWidget {
  const TycoonRankingScreen({super.key});

  @override
  State<TycoonRankingScreen> createState() => _TycoonRankingScreenState();
}

class _TycoonRankingScreenState extends State<TycoonRankingScreen> {
  RankPeriod _period = RankPeriod.allTime;

  static const _periods = <RankPeriod>[
    RankPeriod.daily,
    RankPeriod.weekly,
    RankPeriod.allTime,
  ];

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final currencyName = state.playerCurrencyName;
    final entries = RankingDataProvider.buildTycoonRankings(period: _period);
    final top3 = entries.take(3).toList();
    final rest = entries.length > 3
        ? entries.sublist(3)
        : const <TycoonRankEntry>[];
    final lastThreshold = entries.isNotEmpty ? entries.last.contribution : 10000;
    final signedIn = !state.isLive || state.authenticated;
    final myBalance = signedIn ? (state.playerAvailableBalance ?? 0) : 0;
    final gapToBoard = (lastThreshold - myBalance).clamp(0, lastThreshold);

    return DetailScaffold(
      title: '土豪排行榜',
      scene: BackdropScene.profile,
      bottom: _MyTycoonFooterBar(
        playerName: state.playerDisplayName,
        signedIn: signedIn,
        balance: myBalance,
        gapToBoard: gapToBoard,
        currencyName: currencyName,
        onBoost: () async {
          if (await ensureSignedIn(context) && context.mounted) {
            pushScreen(context, const WalletDetailScreen());
          }
        },
      ),
      body: ListView(
        key: const PageStorageKey('tycoon-ranking-scroll'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _TycoonHeroStage(
            period: _period,
            periods: _periods,
            top3: top3,
            currencyName: currencyName,
            onSelectPeriod: (period) => setState(() => _period = period),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 4,
                height: 15,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      RankingArtPalette.tycoonGold,
                      RankingArtPalette.tycoonGoldDeep,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '黑金荣耀榜 · ${_period.label}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: RankingArtPalette.tycoonGoldBright,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              Text(
                'TOP ${entries.length}',
                style: const TextStyle(
                  color: RankingArtPalette.tycoonGold,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Column(
            children: [
              for (var i = 0; i < rest.length; i++) ...[
                if (i > 0) const SizedBox(height: 9),
                _TycoonRankListTile(
                  entry: rest[i],
                  previousContribution: i == 0
                      ? (top3.isNotEmpty
                            ? top3.last.contribution
                            : rest[i].contribution)
                      : rest[i - 1].contribution,
                  currencyName: currencyName,
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: OriginColors.goldSoft,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: OriginColors.goldBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: RankingArtPalette.tycoonGold,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '土豪榜依据俱乐部内$currencyName消费与礼物打赏贡献值实时排行，登上前三名将解锁专属黑金殿堂勋章与优先调度权益。',
                    style: const TextStyle(
                      color: OriginColors.secondary,
                      fontSize: 11.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TycoonHeroStage extends StatelessWidget {
  const _TycoonHeroStage({
    required this.period,
    required this.periods,
    required this.top3,
    required this.currencyName,
    required this.onSelectPeriod,
  });

  final RankPeriod period;
  final List<RankPeriod> periods;
  final List<TycoonRankEntry> top3;
  final String currencyName;
  final ValueChanged<RankPeriod> onSelectPeriod;

  @override
  Widget build(BuildContext context) {
    final podiumOrder = top3.length >= 3 ? [top3[1], top3[0], top3[2]] : top3;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: OriginColors.goldBorder,
          width: 1.25,
        ),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Stack(
          children: [
            const Positioned.fill(
              child: ArtBackdropLayer(
                asset: HomeArtAssets.tycoonRankStage,
                fallbackColors: [
                  Color(0xFFFFFBEB),
                  Color(0xFFFEF3C7),
                  Color(0xFFFFFFFF),
                ],
                scrimColors: [
                  Color(0xEBFFFDF4),
                  Color(0xEEFEF7DF),
                  Color(0xF6FFFFFF),
                ],
                scrimStops: [0, .5, 1],
                imageOpacity: 0.20,
              ),
            ),
            const Positioned.fill(
              child: CustomPaint(
                painter: TacticalStageOverlayPainter(
                  primaryGlow: RankingArtPalette.tycoonGold,
                  secondaryGlow: RankingArtPalette.tycoonAmber,
                  diamondLattice: true,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const ArtEmblemBadge(
                        asset: HomeArtAssets.emblemTycoonCrown,
                        fallbackIcon: Icons.workspace_premium_rounded,
                        accentColor: RankingArtPalette.tycoonGold,
                        size: 46,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '荣耀殿堂 · 土豪榜',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: RankingArtPalette.tycoonGoldBright,
                                fontSize: 18.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              '尊享黑金贡献席位 · 致敬俱乐部顶级赞助玩家',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: OriginColors.secondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  Row(
                    children: [
                      for (var i = 0; i < periods.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _GoldPeriodTab(
                            key: Key('tycoon-period-${periods[i].name}'),
                            label: periods[i].label,
                            selected: periods[i] == period,
                            onTap: () => onSelectPeriod(periods[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < podiumOrder.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          flex: podiumOrder[i].rank == 1 ? 11 : 10,
                          child: _TycoonPodiumCard(
                            entry: podiumOrder[i],
                            currencyName: currencyName,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TycoonPodiumCard extends StatelessWidget {
  const _TycoonPodiumCard({
    required this.entry,
    required this.currencyName,
  });

  final TycoonRankEntry entry;
  final String currencyName;

  @override
  Widget build(BuildContext context) {
    final isFirst = entry.rank == 1;

    return PodiumPedestal(
      key: Key('tycoon-podium-rank-${entry.rank}'),
      rank: entry.rank,
      height: isFirst ? 176 : 150,
      luxuryGold: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          const SizedBox(height: 6),
          RankedAvatarFrame(
            rank: entry.rank,
            size: isFirst ? 56 : 46,
            asset: entry.avatarAsset,
            monogram: entry.monogram,
            luxuryGold: true,
          ),
          const SizedBox(height: 8),
          RankCrestBadge(rank: entry.rank, compact: true),
          const SizedBox(height: 5),
          Text(
            entry.nickname,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: OriginColors.text,
              fontSize: isFirst ? 14 : 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${entry.vipLevel} · ${entry.honorTitle}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: OriginColors.secondary,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: OriginColors.goldSoft,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: OriginColors.goldBorder),
            ),
            child: Text(
              formatRankingDiamonds(entry.contribution, currencyName),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: RankingArtPalette.tycoonGoldBright,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TycoonRankListTile extends StatelessWidget {
  const _TycoonRankListTile({
    required this.entry,
    required this.previousContribution,
    required this.currencyName,
  });

  final TycoonRankEntry entry;
  final int previousContribution;
  final String currencyName;

  @override
  Widget build(BuildContext context) {
    final diff = (previousContribution - entry.contribution).clamp(0, 9999999);

    return Container(
      key: Key('tycoon-rank-row-${entry.rank}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [OriginColors.surface, Color(0xFFFFFCF0)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: OriginColors.goldBorder),
        boxShadow: const [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Column(
            children: [
              RankCrestBadge(rank: entry.rank, compact: true),
              const SizedBox(height: 4),
              RankDeltaChip(delta: entry.rankDelta),
            ],
          ),
          const SizedBox(width: 8),
          RankedAvatarFrame(
            rank: entry.rank,
            size: 38,
            asset: entry.avatarAsset,
            monogram: entry.monogram,
            luxuryGold: true,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 5,
                  runSpacing: 3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      entry.nickname,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OriginColors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5.5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            RankingArtPalette.tycoonGold,
                            RankingArtPalette.tycoonGoldDeep,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        entry.vipLevel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${entry.honorTitle} · ${entry.favoriteGame}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 96),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatRankingDiamonds(entry.contribution, currencyName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: RankingArtPalette.tycoonGold,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  diff > 0
                      ? '距前名 ${RankingDataProvider.formatNumber(diff)}'
                      : '紧咬前排',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OriginColors.muted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoldPeriodTab extends StatelessWidget {
  const _GoldPeriodTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    colors: [
                      RankingArtPalette.tycoonGold,
                      RankingArtPalette.tycoonGoldDeep,
                    ],
                  )
                : null,
            color: selected ? null : OriginColors.surface,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected
                  ? RankingArtPalette.tycoonGoldDeep
                  : OriginColors.goldBorder,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? Colors.white
                  : RankingArtPalette.tycoonGoldBright,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _MyTycoonFooterBar extends StatelessWidget {
  const _MyTycoonFooterBar({
    required this.playerName,
    required this.signedIn,
    required this.balance,
    required this.gapToBoard,
    required this.currencyName,
    required this.onBoost,
  });

  final String playerName;
  final bool signedIn;
  final int balance;
  final int gapToBoard;
  final String currencyName;
  final VoidCallback onBoost;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFAFFFFFF),
        border: Border(
          top: BorderSide(color: OriginColors.goldBorder),
        ),
        boxShadow: [
          BoxShadow(
            color: OriginColors.cardShadow,
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      RankingArtPalette.tycoonGold,
                      RankingArtPalette.tycoonGoldDeep,
                    ],
                  ),
                ),
                child: const Icon(
                  Icons.diamond_rounded,
                  size: 19,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      signedIn ? '$playerName · 暂未上榜' : '登录后查看我的荣耀席位',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OriginColors.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      signedIn
                          ? '当前余额 ${RankingDataProvider.formatNumber(balance)} $currencyName · 距上榜还差 ${RankingDataProvider.formatNumber(gapToBoard)}'
                          : '充值或打赏即可累计土豪榜贡献值',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OriginColors.secondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                key: const Key('tycoon-boost-button'),
                onPressed: onBoost,
                style: FilledButton.styleFrom(
                  backgroundColor: RankingArtPalette.tycoonGold,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(84, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                child: const Text(
                  '充值冲榜',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
