import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/ranking/ranking_models.dart';
import '../widgets/origin_ui.dart';
import '../widgets/ranking_art_widgets.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'companion_detail_screen.dart';

/// 独立的打手排行页面，默认展示「王牌榜」，支持切换接单榜、好评榜与榜单周期。
class AceRankingScreen extends StatefulWidget {
  const AceRankingScreen({
    super.key,
    this.initialBoard = AceRankBoard.ace,
  });

  final AceRankBoard initialBoard;

  @override
  State<AceRankingScreen> createState() => _AceRankingScreenState();
}

class _AceRankingScreenState extends State<AceRankingScreen> {
  late AceRankBoard _board;
  RankPeriod _period = RankPeriod.weekly;

  static const _periods = <RankPeriod>[
    RankPeriod.weekly,
    RankPeriod.monthly,
    RankPeriod.allTime,
  ];

  @override
  void initState() {
    super.initState();
    _board = widget.initialBoard;
  }

  void _openCompanion(Companion companion) {
    pushScreen(context, CompanionDetailScreen(companion: companion));
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final entries = RankingDataProvider.buildAceRankings(
      state.companions,
      board: _board,
      period: _period,
    );
    final top3 = entries.take(3).toList();
    final rest = entries.length > 3 ? entries.sublist(3) : const <AceRankEntry>[];

    return DetailScaffold(
      title: '打手排行',
      scene: BackdropScene.find,
      body: ListView(
        key: const PageStorageKey('ace-ranking-scroll'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _AceHeroStage(
            board: _board,
            period: _period,
            top3: top3,
            onSelectBoard: (board) => setState(() => _board = board),
            onSelectPeriod: (period) => setState(() => _period = period),
            periods: _periods,
            onTapEntry: (entry) => _openCompanion(entry.companion),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 4,
                height: 15,
                decoration: BoxDecoration(
                  color: RankingArtPalette.aceLime,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_board.label} · 完整排位',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: OriginColors.text,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              Text(
                '共 ${entries.length} 位王牌打手',
                style: const TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (entries.isEmpty)
            const Surface(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    '暂无打手排行数据',
                    style: TextStyle(color: OriginColors.secondary),
                  ),
                ),
              ),
            )
          else if (rest.isEmpty)
            const Surface(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: Text(
                    '当前所有打手均已登上领奖台',
                    style: TextStyle(color: OriginColors.secondary),
                  ),
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < rest.length; i++) ...[
                  if (i > 0) const SizedBox(height: 9),
                  _AceRankListTile(
                    entry: rest[i],
                    onTap: () => _openCompanion(rest[i].companion),
                  ),
                ],
              ],
            ),
          const SizedBox(height: 16),
          _AceRuleFootnote(board: _board),
        ],
      ),
    );
  }
}

class _AceHeroStage extends StatelessWidget {
  const _AceHeroStage({
    required this.board,
    required this.period,
    required this.top3,
    required this.periods,
    required this.onSelectBoard,
    required this.onSelectPeriod,
    required this.onTapEntry,
  });

  final AceRankBoard board;
  final RankPeriod period;
  final List<AceRankEntry> top3;
  final List<RankPeriod> periods;
  final ValueChanged<AceRankBoard> onSelectBoard;
  final ValueChanged<RankPeriod> onSelectPeriod;
  final ValueChanged<AceRankEntry> onTapEntry;

  @override
  Widget build(BuildContext context) {
    final podiumOrder = top3.length >= 3 ? [top3[1], top3[0], top3[2]] : top3;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: OriginColors.limeSoftBorder,
          width: 1.2,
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
                asset: HomeArtAssets.aceRankStage,
                fallbackColors: [
                  OriginColors.limeSoft,
                  OriginColors.mintWash,
                  Color(0xFFFFFFFF),
                ],
                scrimColors: [
                  Color(0xECF4FDE2),
                  Color(0xEDF0FDFA),
                  Color(0xF6FFFFFF),
                ],
                scrimStops: [0, .5, 1],
                imageOpacity: 0.14,
              ),
            ),
            const Positioned.fill(
              child: CustomPaint(
                painter: TacticalStageOverlayPainter(
                  primaryGlow: RankingArtPalette.aceLime,
                  secondaryGlow: RankingArtPalette.aceViolet,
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
                        asset: HomeArtAssets.emblemAceCrown,
                        fallbackIcon: Icons.military_tech_rounded,
                        accentColor: RankingArtPalette.aceLime,
                        size: 44,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '起源 · ${board.label}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OriginColors.text,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OriginColors.limeSoft,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: OriginColors.limeSoftBorder,
                                    ),
                                  ),
                                  child: const Text(
                                    'S6 认证',
                                    style: TextStyle(
                                      color: OriginColors.accentDeep,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              board.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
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
                  const SizedBox(height: 12),
                  // 榜单子类别切换（王牌榜 / 接单榜 / 好评榜）
                  Row(
                    children: [
                      for (var i = 0; i < AceRankBoard.values.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _BoardTabChip(
                            key: Key('ace-board-tab-${AceRankBoard.values[i].name}'),
                            label: AceRankBoard.values[i].label,
                            selected: AceRankBoard.values[i] == board,
                            accent: RankingArtPalette.aceLime,
                            onTap: () => onSelectBoard(AceRankBoard.values[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  // 周期筛选
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < periods.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        _PeriodPill(
                          key: Key('ace-period-${periods[i].name}'),
                          label: periods[i].label,
                          selected: periods[i] == period,
                          accent: OriginColors.infoDeep,
                          onTap: () => onSelectPeriod(periods[i]),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (podiumOrder.isNotEmpty)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < podiumOrder.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            flex: podiumOrder[i].rank == 1 ? 11 : 10,
                            child: _AcePodiumCard(
                              entry: podiumOrder[i],
                              onTap: () => onTapEntry(podiumOrder[i]),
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

class _AcePodiumCard extends StatelessWidget {
  const _AcePodiumCard({required this.entry, required this.onTap});

  final AceRankEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isFirst = entry.rank == 1;
    final companion = entry.companion;
    final online = companion.availability == CompanionAvailability.online;

    return GestureDetector(
      key: Key('ace-podium-rank-${entry.rank}'),
      onTap: onTap,
      child: PodiumPedestal(
        rank: entry.rank,
        height: isFirst ? 172 : 148,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            const SizedBox(height: 6),
            RankedAvatarFrame(
              rank: entry.rank,
              size: isFirst ? 56 : 46,
              imageUrl: companion.avatarUrl,
              asset: resolvedCompanionAvatarAsset(companion.avatarAsset),
              showOnlineDot: online,
            ),
            const SizedBox(height: 8),
            RankCrestBadge(rank: entry.rank, compact: true),
            const SizedBox(height: 5),
            Text(
              companion.name,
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
              entry.badgeLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: isFirst
                    ? OriginColors.limeSoft
                    : OriginColors.infoSoft,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isFirst
                      ? OriginColors.limeSoftBorder
                      : OriginColors.infoBorder,
                ),
              ),
              child: Text(
                entry.metricValue,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isFirst
                      ? OriginColors.accentDeep
                      : OriginColors.infoDeep,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AceRankListTile extends StatelessWidget {
  const _AceRankListTile({required this.entry, required this.onTap});

  final AceRankEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final companion = entry.companion;
    final online = companion.availability == CompanionAvailability.online;

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: OriginColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TwitchDiscoveryColors.pillBorder),
          boxShadow: const [
            BoxShadow(
              color: OriginColors.cardShadow,
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: InkWell(
          key: Key('ace-rank-row-${entry.rank}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Column(
                  children: [
                    RankCrestBadge(rank: entry.rank),
                    const SizedBox(height: 4),
                    RankDeltaChip(delta: entry.rankDelta),
                  ],
                ),
                const SizedBox(width: 10),
                RankedAvatarFrame(
                  rank: entry.rank,
                  size: 44,
                  imageUrl: companion.avatarUrl,
                  asset: resolvedCompanionAvatarAsset(companion.avatarAsset),
                  showOnlineDot: online,
                ),
                const SizedBox(width: 11),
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
                            companion.name,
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
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: OriginColors.infoSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: OriginColors.infoBorder,
                              ),
                            ),
                            child: Text(
                              entry.badgeLabel,
                              style: const TextStyle(
                                color: OriginColors.infoDeep,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${companion.games.join(' · ')} · ${entry.displayOrders} 单 · ${companion.rating.toStringAsFixed(2)}★',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.secondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      entry.metricValue,
                      style: const TextStyle(
                        color: RankingArtPalette.aceLime,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.metricLabel,
                      style: const TextStyle(
                        color: OriginColors.muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: OriginColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BoardTabChip extends StatelessWidget {
  const _BoardTabChip({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? OriginColors.signal
                : OriginColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? OriginColors.limeBorder
                  : OriginColors.border,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? OriginColors.ink : OriginColors.secondary,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: selected
                ? OriginColors.infoSoft
                : OriginColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? OriginColors.infoBorder
                  : OriginColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? accent : OriginColors.secondary,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _AceRuleFootnote extends StatelessWidget {
  const _AceRuleFootnote({required this.board});

  final AceRankBoard board;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: OriginColors.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: OriginColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: OriginColors.info,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${board.label}依据真实订单完成量、玩家好评率与准点履约综合加权统计，每小时刷新一次。点击任意打手即可查看资料并预约。',
              style: const TextStyle(
                color: OriginColors.secondary,
                fontSize: 11.5,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
