import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/discovery/catalog_mappers.dart';
import '../features/ranking/live_leaderboard_models.dart';
import '../features/ranking/ranking_models.dart';
import '../widgets/origin_ui.dart';
import '../widgets/ranking_art_widgets.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'companion_detail_screen.dart';

/// 在线俱乐部实时榜单详情页：
/// - 严格按服务端当前生效策略渲染榜种（王牌榜/星光榜/战报榜/勋章榜）与已开启周期（日榜/周榜/月榜）；
/// - 延续亮色活力电竞体系，支持 Top 3 领奖台、第 4~10 名空席对齐、我的排名、手动刷新及陪玩主页跳转。
class LiveLeaderboardScreen extends StatefulWidget {
  const LiveLeaderboardScreen({
    super.key,
    this.initialSummary,
    this.initialTrackCode,
    this.initialPeriodType,
  });

  final LiveLeaderboardSummary? initialSummary;
  final String? initialTrackCode;
  final String? initialPeriodType;

  @override
  State<LiveLeaderboardScreen> createState() => _LiveLeaderboardScreenState();
}

class _LiveLeaderboardScreenState extends State<LiveLeaderboardScreen> {
  LiveLeaderboardSummary? _summary;
  String _activePeriod = '';
  String _activeTrack = '';
  final Map<String, Map<String, LiveLeaderboardBoard>> _periodCache = {};

  bool _loadingStrategy = true;
  bool _loadingPeriod = false;
  bool _refreshing = false;
  bool _refreshFailed = false;
  String? _strategyError;
  String? _periodError;

  int _requestGen = 0;
  bool _scopeBound = false;
  String? _ownerTenant;
  NoticeSession? _ownerSession;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSummary;
    if (initial != null) {
      _summary = initial;
      _loadingStrategy = false;
      _resolveInitialSelection(initial);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = ClubScope.of(context);
    final tenant = state.tenantCode;
    final session = state.noticeSession;
    if (_scopeBound && _ownerTenant == tenant && _ownerSession == session) {
      return;
    }
    final scopeChanged = _scopeBound;
    _scopeBound = true;
    _ownerTenant = tenant;
    _ownerSession = session;

    if (scopeChanged) {
      _requestGen++;
      _summary = null;
      _activePeriod = '';
      _activeTrack = '';
      _periodCache.clear();
      _loadingStrategy = true;
      _loadingPeriod = false;
      _refreshing = false;
      _refreshFailed = false;
      _strategyError = null;
      _periodError = null;
    }

    if (_summary?.strategy != null && _activePeriod.isNotEmpty) {
      _loadPeriod(_activePeriod, showSkeleton: true);
    } else {
      _loadStrategyAndPeriod();
    }
  }

  void _resolveInitialSelection(LiveLeaderboardSummary summary) {
    final periods = summary.strategy?.periods ?? const <LiveLeaderboardPeriod>[];
    final requestedPeriod = widget.initialPeriodType?.toUpperCase() ?? '';
    if (requestedPeriod.isNotEmpty &&
        periods.any((p) => p.code == requestedPeriod)) {
      _activePeriod = requestedPeriod;
    } else if (_activePeriod.isNotEmpty &&
        periods.any((p) => p.code == _activePeriod)) {
      // 保持当前选中周期
    } else {
      _activePeriod = summary.defaultPeriodCode;
    }

    final tracks = summary.strategy?.tracks ?? const <LiveLeaderboardTrack>[];
    final requestedTrack = widget.initialTrackCode?.toUpperCase() ?? '';
    if (requestedTrack.isNotEmpty &&
        tracks.any((t) => t.code == requestedTrack)) {
      _activeTrack = requestedTrack;
    } else if (_activeTrack.isNotEmpty &&
        tracks.any((t) => t.code == _activeTrack)) {
      // 保持当前选中榜种
    } else if (tracks.isNotEmpty) {
      _activeTrack = tracks.first.code;
    } else {
      final preview = summary.boardsForPeriod(_activePeriod);
      if (requestedTrack.isNotEmpty &&
          preview.any((b) => b.trackCode == requestedTrack)) {
        _activeTrack = requestedTrack;
      } else if (preview.isNotEmpty) {
        _activeTrack = preview.first.trackCode;
      }
    }
  }

  bool _isCurrentScope(int gen, String tenant, NoticeSession? session) {
    if (!mounted || gen != _requestGen) return false;
    final state = ClubScope.maybeOf(context);
    if (state == null) return false;
    return state.tenantCode == tenant && state.noticeSession == session;
  }

  Future<void> _loadStrategyAndPeriod() async {
    final state = ClubScope.of(context);
    final gen = ++_requestGen;
    final tenant = state.tenantCode;
    final session = state.noticeSession;

    setState(() {
      _loadingStrategy = true;
      _strategyError = null;
      _periodError = null;
      _refreshFailed = false;
    });

    try {
      final next = await state.playerLibrary.leaderboardStrategy();
      if (!_isCurrentScope(gen, tenant, session)) return;
      setState(() {
        _summary = next;
        _loadingStrategy = false;
        _strategyError = null;
        _resolveInitialSelection(next);
      });
      if (next.configured &&
          next.strategy != null &&
          _activePeriod.isNotEmpty) {
        await _loadPeriod(_activePeriod, showSkeleton: true);
      }
    } on ApiError catch (error) {
      if (!_isCurrentScope(gen, tenant, session)) return;
      setState(() {
        _loadingStrategy = false;
        _strategyError = error.message.trim().isNotEmpty
            ? error.message.trim()
            : '榜单策略加载失败';
      });
    } catch (_) {
      if (!_isCurrentScope(gen, tenant, session)) return;
      setState(() {
        _loadingStrategy = false;
        _strategyError = '榜单暂时无法加载，请检查网络后重试';
      });
    }
  }

  Future<void> _loadPeriod(
    String periodType, {
    required bool showSkeleton,
  }) async {
    final strategy = _summary?.strategy;
    if (strategy == null || strategy.id.isEmpty || periodType.isEmpty) return;

    final state = ClubScope.of(context);
    final gen = ++_requestGen;
    final tenant = state.tenantCode;
    final session = state.noticeSession;

    setState(() {
      if (showSkeleton) {
        _loadingPeriod = true;
      }
      _periodError = null;
      _refreshFailed = false;
    });

    try {
      final pages = await state.playerLibrary.leaderboardPeriod(
        strategy.id,
        periodType,
      );
      if (!_isCurrentScope(gen, tenant, session)) return;
      setState(() {
        final merged = Map<String, LiveLeaderboardBoard>.from(
          _periodCache[periodType] ?? const {},
        )..addAll(pages);
        _periodCache[periodType] = merged;
        _loadingPeriod = false;
        _periodError = null;
        _refreshFailed = false;
      });
    } on ApiError catch (error) {
      if (!_isCurrentScope(gen, tenant, session)) return;
      setState(() {
        _loadingPeriod = false;
        _periodError = error.message.trim().isNotEmpty
            ? error.message.trim()
            : '榜单数据加载失败';
      });
    } catch (_) {
      if (!_isCurrentScope(gen, tenant, session)) return;
      setState(() {
        _loadingPeriod = false;
        _periodError = '榜单数据暂时无法加载，请重试';
      });
    }
  }

  Future<void> _handleRefresh() async {
    if (_refreshing) return;
    final state = ClubScope.of(context);
    final gen = ++_requestGen;
    final tenant = state.tenantCode;
    final session = state.noticeSession;

    setState(() {
      _refreshing = true;
      _refreshFailed = false;
    });

    try {
      final latestStrategy = await state.playerLibrary.leaderboardStrategy();
      if (!_isCurrentScope(gen, tenant, session)) return;

      final previousStrategyId = _summary?.strategy?.id ?? '';
      final strategyChanged =
          latestStrategy.configured != _summary?.configured ||
          (latestStrategy.strategy?.id ?? '') != previousStrategyId;

      if (strategyChanged) {
        _periodCache.clear();
      }
      _summary = latestStrategy;
      _strategyError = null;
      _resolveInitialSelection(latestStrategy);

      if (!latestStrategy.configured ||
          latestStrategy.strategy == null ||
          _activePeriod.isEmpty) {
        setState(() {
          _refreshing = false;
          _loadingStrategy = false;
          _loadingPeriod = false;
        });
        return;
      }

      final pages = await state.playerLibrary.leaderboardPeriod(
        latestStrategy.strategy!.id,
        _activePeriod,
      );
      if (!_isCurrentScope(gen, tenant, session)) return;

      final expectedTracks = latestStrategy.strategy!.tracks
          .map((t) => t.code)
          .toList();
      final allPresent = expectedTracks.every(pages.containsKey);

      setState(() {
        final merged = Map<String, LiveLeaderboardBoard>.from(
          _periodCache[_activePeriod] ?? const {},
        )..addAll(pages);
        _periodCache[_activePeriod] = merged;
        _refreshing = false;
        _loadingPeriod = false;
        _periodError = null;
        _refreshFailed = !allPresent;
      });
    } catch (_) {
      if (!_isCurrentScope(gen, tenant, session)) return;
      setState(() {
        _refreshing = false;
        _refreshFailed = true;
      });
    }
  }

  void _selectPeriod(String periodType) {
    if (periodType == _activePeriod) return;
    setState(() {
      _activePeriod = periodType;
      _periodError = null;
      _refreshFailed = false;
    });
    final cached = _periodCache[periodType];
    _loadPeriod(periodType, showSkeleton: cached == null || cached.isEmpty);
  }

  void _selectTrack(String trackCode) {
    if (trackCode == _activeTrack) return;
    setState(() => _activeTrack = trackCode);
  }

  void _openPlaymate(ClubState state, LiveLeaderboardRow row) {
    if (!row.canOpenPlaymateProfile) return;
    final matched = state.companions
        .where(
          (item) =>
              item.id == row.playmateProfileId ||
              item.playmateProfileId == row.playmateProfileId,
        )
        .firstOrNull;
    pushScreen(
      context,
      CompanionDetailScreen(
        companion:
            matched ??
            mapPlaymate({
              'playmateProfileId': row.playmateProfileId,
              'nickname': row.displayName,
              'avatar': row.avatarUrl,
            }),
      ),
    );
  }

  LiveLeaderboardBoard? _resolveCurrentBoard() {
    final periodMap = _periodCache[_activePeriod];
    final fullBoard = periodMap?[_activeTrack];
    if (fullBoard != null) return fullBoard;

    final previewBoards =
        _summary?.boardsForPeriod(_activePeriod) ??
        const <LiveLeaderboardBoard>[];
    return previewBoards
        .where((b) => b.trackCode == _activeTrack)
        .firstOrNull;
  }

  String _resolveAsOf(LiveLeaderboardBoard? currentBoard) {
    if (currentBoard != null && currentBoard.asOf.trim().isNotEmpty) {
      return currentBoard.asOf.trim();
    }
    return _summary?.asOf.trim() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final state = ClubScope.of(context);
    final strategy = _summary?.strategy;
    final pageTitle = strategy != null && strategy.displayTitle.isNotEmpty
        ? strategy.displayTitle
        : '俱乐部榜单';

    if (_loadingStrategy && _summary == null) {
      return DetailScaffold(
        title: pageTitle,
        scene: BackdropScene.find,
        body: const _LeaderboardSkeletonBody(),
      );
    }

    if (_strategyError != null && _summary == null) {
      return DetailScaffold(
        title: pageTitle,
        scene: BackdropScene.find,
        body: TwitchEmptyState(
          icon: Icons.leaderboard_rounded,
          title: '榜单暂时无法加载',
          subtitle: _strategyError!,
          accent: OriginColors.accent,
          actionLabel: '重新加载',
          actionKey: const Key('live-leaderboard-retry'),
          onAction: _loadStrategyAndPeriod,
        ),
      );
    }

    final summary = _summary;
    final tracks = strategy?.tracks ?? const <LiveLeaderboardTrack>[];
    final periods = strategy?.periods ?? const <LiveLeaderboardPeriod>[];
    if (summary == null || !summary.configured || strategy == null || tracks.isEmpty) {
      return DetailScaffold(
        title: pageTitle,
        scene: BackdropScene.find,
        actions: [
          IconButton(
            tooltip: '刷新榜单',
            onPressed: _refreshing ? null : _handleRefresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        body: const TwitchEmptyState(
          icon: Icons.emoji_events_outlined,
          title: '暂时没有开放的榜单',
          subtitle: '俱乐部开启榜单活动后会在这里展示',
          accent: OriginColors.muted,
        ),
      );
    }

    final selectedTrack =
        tracks.where((t) => t.code == _activeTrack).firstOrNull ?? tracks.first;
    final trackTheme = _TrackVisualTheme.of(selectedTrack.code);
    final currentBoard = _resolveCurrentBoard();
    final hasFullPeriodData =
        _periodCache[_activePeriod]?.containsKey(selectedTrack.code) == true;
    final rows = currentBoard?.rows ?? const <LiveLeaderboardRow>[];
    final rowsByRank = <int, LiveLeaderboardRow>{
      for (final row in rows)
        if (row.publicRank > 0) row.publicRank: row,
    };
    final detailSlots = resolveLiveLeaderboardDetailSlots(
      rows.map((r) => r.publicRank),
      configuredTopN: strategy.topN,
    );
    final asOfText = _formatAsOf(_resolveAsOf(currentBoard));
    final mySummary =
        selectedTrack.code == 'HONOR' ? currentBoard?.mySummary : null;

    return DetailScaffold(
      title: pageTitle,
      scene: selectedTrack.code == 'HONOR'
          ? BackdropScene.profile
          : BackdropScene.find,
      actions: [
        IconButton(
          key: const Key('live-leaderboard-refresh'),
          tooltip: _refreshing ? '正在刷新榜单数据' : '刷新榜单数据',
          onPressed: _refreshing ? null : _handleRefresh,
          icon: _refreshing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded),
        ),
      ],
      bottom: mySummary != null
          ? _MyHonorFooterBar(
              summary: mySummary,
              playerCurrencyName: state.playerCurrencyName,
              providerCurrencyName: state.providerCurrencyName,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _handleRefresh,
        child: ListView(
          key: const PageStorageKey('live-leaderboard-scroll'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _LiveHeroStage(
              strategy: strategy,
              tracks: tracks,
              periods: periods,
              selectedTrack: selectedTrack,
              activePeriod: _activePeriod,
              board: currentBoard,
              theme: trackTheme,
              loadingPeriod: _loadingPeriod && !hasFullPeriodData,
              refreshing: _refreshing,
              refreshFailed: _refreshFailed,
              asOfText: asOfText,
              rowsByRank: rowsByRank,
              playerCurrencyName: state.playerCurrencyName,
              providerCurrencyName: state.providerCurrencyName,
              onSelectTrack: _selectTrack,
              onSelectPeriod: _selectPeriod,
              onRefresh: _handleRefresh,
              onTapRow: (row) => _openPlaymate(state, row),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 4,
                  height: 15,
                  decoration: BoxDecoration(
                    color: trackTheme.accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${selectedTrack.name} · ${defaultLeaderboardPeriodName(_activePeriod)}完整排位',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: OriginColors.text,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  currentBoard != null && currentBoard.total > 0
                      ? '共 ${currentBoard.total} 人上榜'
                      : 'TOP ${strategy.topN}',
                  style: const TextStyle(
                    color: OriginColors.secondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loadingPeriod && !hasFullPeriodData)
              const _RankingListSkeleton()
            else if (_periodError != null && !hasFullPeriodData)
              TwitchEmptyState(
                icon: Icons.leaderboard_outlined,
                title: '榜单数据加载失败',
                subtitle: _periodError!,
                accent: OriginColors.danger,
                actionLabel: '重新加载',
                onAction: () => _loadPeriod(_activePeriod, showSkeleton: true),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
              )
            else
              Column(
                children: [
                  for (var i = 0; i < detailSlots.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    if (rowsByRank[detailSlots[i]] case final row?)
                      _LiveRankRowTile(
                        row: row,
                        trackCode: selectedTrack.code,
                        theme: trackTheme,
                        playerCurrencyName: state.playerCurrencyName,
                        providerCurrencyName: state.providerCurrencyName,
                        onTap: row.canOpenPlaymateProfile
                            ? () => _openPlaymate(state, row)
                            : null,
                      )
                    else
                      _LiveRankPlaceholderTile(rank: detailSlots[i]),
                  ],
                ],
              ),
            if ((currentBoard?.ruleSummary ?? '').trim().isNotEmpty ||
                strategy.subtitle.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              _LeaderboardRuleFootnote(
                text: (currentBoard?.ruleSummary ?? '').trim().isNotEmpty
                    ? currentBoard!.ruleSummary.trim()
                    : strategy.subtitle.trim(),
                accent: trackTheme.accent,
                softBg: trackTheme.softBg,
                borderColor: trackTheme.borderColor,
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatAsOf(String raw) {
    if (raw.isEmpty) return '';
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return raw;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(parsed.month)}-${two(parsed.day)} ${two(parsed.hour)}:${two(parsed.minute)}';
  }
}

class _TrackVisualTheme {
  const _TrackVisualTheme({
    required this.accent,
    required this.accentDeep,
    required this.softBg,
    required this.borderColor,
    required this.stageColors,
    required this.stageScrimColors,
    required this.stageAsset,
    required this.emblemIcon,
    required this.luxuryGold,
    required this.activeTabFill,
    required this.activeTabText,
  });

  final Color accent;
  final Color accentDeep;
  final Color softBg;
  final Color borderColor;
  final List<Color> stageColors;
  final List<Color> stageScrimColors;
  final String stageAsset;
  final IconData emblemIcon;
  final bool luxuryGold;
  final Color activeTabFill;
  final Color activeTabText;

  static _TrackVisualTheme of(String trackCode) =>
      switch (trackCode.toUpperCase()) {
        'HONOR' => const _TrackVisualTheme(
          accent: RankingArtPalette.tycoonGold,
          accentDeep: RankingArtPalette.tycoonGoldBright,
          softBg: OriginColors.goldSoft,
          borderColor: OriginColors.goldBorder,
          stageColors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7), Colors.white],
          stageScrimColors: [
            Color(0xEBFFFDF4),
            Color(0xEEFEF7DF),
            Color(0xF6FFFFFF),
          ],
          stageAsset: HomeArtAssets.tycoonRankStage,
          emblemIcon: Icons.workspace_premium_rounded,
          luxuryGold: true,
          activeTabFill: RankingArtPalette.tycoonGold,
          activeTabText: Colors.white,
        ),
        'GIFT_POPULARITY' => const _TrackVisualTheme(
          accent: OriginColors.violet,
          accentDeep: Color(0xFF5B21B6),
          softBg: OriginColors.violetSoft,
          borderColor: OriginColors.violetBorder,
          stageColors: [Color(0xFFF5F3FF), Color(0xFFEDE9FE), Colors.white],
          stageScrimColors: [
            Color(0xECF8F5FF),
            Color(0xEEF2ECFF),
            Color(0xF6FFFFFF),
          ],
          stageAsset: HomeArtAssets.aceRankStage,
          emblemIcon: Icons.auto_awesome_rounded,
          luxuryGold: false,
          activeTabFill: OriginColors.violet,
          activeTabText: Colors.white,
        ),
        'REPUTATION' => const _TrackVisualTheme(
          accent: OriginColors.info,
          accentDeep: OriginColors.infoDeep,
          softBg: OriginColors.infoSoft,
          borderColor: OriginColors.infoBorder,
          stageColors: [Color(0xFFE6F7F5), Color(0xFFF0FDFA), Colors.white],
          stageScrimColors: [
            Color(0xECEBFBF9),
            Color(0xEEF2FDFB),
            Color(0xF6FFFFFF),
          ],
          stageAsset: HomeArtAssets.aceRankStage,
          emblemIcon: Icons.verified_rounded,
          luxuryGold: false,
          activeTabFill: OriginColors.info,
          activeTabText: Colors.white,
        ),
        _ => const _TrackVisualTheme(
          accent: OriginColors.accent,
          accentDeep: OriginColors.accentDeep,
          softBg: OriginColors.limeSoft,
          borderColor: OriginColors.limeSoftBorder,
          stageColors: [OriginColors.limeSoft, OriginColors.mintWash, Colors.white],
          stageScrimColors: [
            Color(0xECF4FDE2),
            Color(0xEDF0FDFA),
            Color(0xF6FFFFFF),
          ],
          stageAsset: HomeArtAssets.aceRankStage,
          emblemIcon: Icons.military_tech_rounded,
          luxuryGold: false,
          activeTabFill: OriginColors.signal,
          activeTabText: OriginColors.ink,
        ),
      };
}

class _LiveHeroStage extends StatelessWidget {
  const _LiveHeroStage({
    required this.strategy,
    required this.tracks,
    required this.periods,
    required this.selectedTrack,
    required this.activePeriod,
    required this.board,
    required this.theme,
    required this.loadingPeriod,
    required this.refreshing,
    required this.refreshFailed,
    required this.asOfText,
    required this.rowsByRank,
    required this.playerCurrencyName,
    required this.providerCurrencyName,
    required this.onSelectTrack,
    required this.onSelectPeriod,
    required this.onRefresh,
    required this.onTapRow,
  });

  final LiveLeaderboardStrategy strategy;
  final List<LiveLeaderboardTrack> tracks;
  final List<LiveLeaderboardPeriod> periods;
  final LiveLeaderboardTrack selectedTrack;
  final String activePeriod;
  final LiveLeaderboardBoard? board;
  final _TrackVisualTheme theme;
  final bool loadingPeriod;
  final bool refreshing;
  final bool refreshFailed;
  final String asOfText;
  final Map<int, LiveLeaderboardRow> rowsByRank;
  final String playerCurrencyName;
  final String providerCurrencyName;
  final ValueChanged<String> onSelectTrack;
  final ValueChanged<String> onSelectPeriod;
  final VoidCallback onRefresh;
  final ValueChanged<LiveLeaderboardRow> onTapRow;

  @override
  Widget build(BuildContext context) {
    final modeLabel = strategy.isExactMode ? '实时成绩' : '荣誉等级';
    final subtitleText = (board?.ruleSummary ?? '').trim().isNotEmpty
        ? board!.ruleSummary.trim()
        : (strategy.subtitle.trim().isNotEmpty
              ? strategy.subtitle.trim()
              : '${defaultLeaderboardPeriodName(activePeriod)}实时排行');

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.borderColor, width: 1.2),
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
            Positioned.fill(
              child: ArtBackdropLayer(
                asset: theme.stageAsset,
                fallbackColors: theme.stageColors,
                scrimColors: theme.stageScrimColors,
                scrimStops: const [0, .5, 1],
                imageOpacity: 0.14,
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: TacticalStageOverlayPainter(
                  primaryGlow: theme.accent,
                  secondaryGlow: theme.accentDeep,
                  diamondLattice: theme.luxuryGold,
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
                      ArtEmblemBadge(
                        asset: '',
                        fallbackIcon: theme.emblemIcon,
                        accentColor: theme.accent,
                        size: 44,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  selectedTrack.name,
                                  style: const TextStyle(
                                    color: OriginColors.text,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.softBg,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: theme.borderColor,
                                    ),
                                  ),
                                  child: Text(
                                    '$modeLabel · TOP ${strategy.topN}',
                                    style: TextStyle(
                                      color: theme.accentDeep,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              subtitleText,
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
                  if (tracks.length > 1) ...[
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 0; i < tracks.length; i++) ...[
                            if (i > 0) const SizedBox(width: 7),
                            _TrackTabChip(
                              key: Key(
                                'live-leaderboard-track-${tracks[i].code}',
                              ),
                              label: tracks[i].name,
                              selected: tracks[i].code == selectedTrack.code,
                              theme: _TrackVisualTheme.of(tracks[i].code),
                              onTap: () => onSelectTrack(tracks[i].code),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (periods.isNotEmpty)
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final period in periods)
                                _PeriodSwitchPill(
                                  key: Key(
                                    'live-leaderboard-period-${period.code}',
                                  ),
                                  label: period.name,
                                  selected: period.code == activePeriod,
                                  accent: theme.accentDeep,
                                  softBg: theme.softBg,
                                  borderColor: theme.borderColor,
                                  onTap: periods.length > 1
                                      ? () => onSelectPeriod(period.code)
                                      : null,
                                ),
                            ],
                          ),
                        ),
                      if (refreshing || refreshFailed || asOfText.isNotEmpty)
                        GestureDetector(
                          onTap: refreshing ? null : onRefresh,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                refreshFailed
                                    ? Icons.error_outline_rounded
                                    : Icons.schedule_rounded,
                                size: 12.5,
                                color: refreshFailed
                                    ? OriginColors.danger
                                    : OriginColors.muted,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                refreshing
                                    ? '刷新中…'
                                    : refreshFailed
                                    ? '刷新失败，点击重试'
                                    : '截至 $asOfText',
                                style: TextStyle(
                                  color: refreshFailed
                                      ? OriginColors.danger
                                      : OriginColors.muted,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (loadingPeriod)
                    const _PodiumSkeleton()
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final rank in const [2, 1, 3]) ...[
                          if (rank != 2) const SizedBox(width: 8),
                          Expanded(
                            flex: rank == 1 ? 11 : 10,
                            child: _LivePodiumCard(
                              rank: rank,
                              row: rowsByRank[rank],
                              trackCode: selectedTrack.code,
                              theme: theme,
                              playerCurrencyName: playerCurrencyName,
                              providerCurrencyName: providerCurrencyName,
                              onTap:
                                  rowsByRank[rank]?.canOpenPlaymateProfile ==
                                      true
                                  ? () => onTapRow(rowsByRank[rank]!)
                                  : null,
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

class _LivePodiumCard extends StatelessWidget {
  const _LivePodiumCard({
    required this.rank,
    required this.row,
    required this.trackCode,
    required this.theme,
    required this.playerCurrencyName,
    required this.providerCurrencyName,
    this.onTap,
  });

  final int rank;
  final LiveLeaderboardRow? row;
  final String trackCode;
  final _TrackVisualTheme theme;
  final String playerCurrencyName;
  final String providerCurrencyName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isFirst = rank == 1;
    final entry = row;
    final metricText = entry?.resolvedMetricText(
      trackCode: trackCode,
      playerCurrencyName: playerCurrencyName,
      providerCurrencyName: providerCurrencyName,
    );

    final pedestal = PodiumPedestal(
      key: Key('live-podium-rank-$rank'),
      rank: rank,
      height: isFirst ? 168 : 146,
      luxuryGold: theme.luxuryGold,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          const SizedBox(height: 6),
          if (entry != null)
            RankedAvatarFrame(
              rank: rank,
              size: isFirst ? 54 : 44,
              imageUrl: entry.avatarUrl,
              monogram: entry.monogram,
              luxuryGold: theme.luxuryGold,
            )
          else
            Container(
              width: isFirst ? 54 : 44,
              height: isFirst ? 54 : 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: OriginColors.raised,
                border: Border.all(color: OriginColors.border),
              ),
              child: Icon(
                Icons.person_outline_rounded,
                size: isFirst ? 26 : 22,
                color: OriginColors.muted,
              ),
            ),
          const SizedBox(height: 8),
          RankCrestBadge(rank: rank, compact: true),
          const SizedBox(height: 5),
          Text(
            entry != null ? entry.displayName : '虚位以待',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: entry != null ? OriginColors.text : OriginColors.muted,
              fontSize: isFirst ? 13.5 : 12,
              fontWeight: entry != null ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
            decoration: BoxDecoration(
              color: entry != null ? theme.softBg : OriginColors.raised,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: entry != null ? theme.borderColor : OriginColors.border,
              ),
            ),
            child: Text(
              metricText != null && metricText.isNotEmpty ? metricText : '—',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: entry != null ? theme.accentDeep : OriginColors.muted,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return pedestal;
    return GestureDetector(onTap: onTap, child: pedestal);
  }
}

class _LiveRankRowTile extends StatelessWidget {
  const _LiveRankRowTile({
    required this.row,
    required this.trackCode,
    required this.theme,
    required this.playerCurrencyName,
    required this.providerCurrencyName,
    this.onTap,
  });

  final LiveLeaderboardRow row;
  final String trackCode;
  final _TrackVisualTheme theme;
  final String playerCurrencyName;
  final String providerCurrencyName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final metricText = row.resolvedMetricText(
      trackCode: trackCode,
      playerCurrencyName: playerCurrencyName,
      providerCurrencyName: providerCurrencyName,
    );
    final roleLabel = row.isPlaymate ? '认证陪玩师' : '俱乐部玩家';

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: OriginColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: OriginColors.border),
          boxShadow: const [
            BoxShadow(
              color: OriginColors.cardShadow,
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: InkWell(
          key: Key('live-rank-row-${row.publicRank}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                RankCrestBadge(rank: row.publicRank, compact: true),
                const SizedBox(width: 10),
                RankedAvatarFrame(
                  rank: row.publicRank,
                  size: 38,
                  imageUrl: row.avatarUrl,
                  monogram: row.monogram,
                  luxuryGold: theme.luxuryGold,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        roleLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OriginColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 116),
                  child: Text(
                    metricText.isNotEmpty ? metricText : '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: theme.accentDeep,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: OriginColors.muted,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveRankPlaceholderTile extends StatelessWidget {
  const _LiveRankPlaceholderTile({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('live-rank-placeholder-$rank'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: OriginColors.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: OriginColors.divider),
      ),
      child: Row(
        children: [
          RankCrestBadge(rank: rank, compact: true),
          const SizedBox(width: 10),
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: OriginColors.raised,
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              size: 19,
              color: OriginColors.muted,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              '待上榜',
              style: TextStyle(
                color: OriginColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Text(
            '—',
            style: TextStyle(
              color: OriginColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackTabChip extends StatelessWidget {
  const _TrackTabChip({
    super.key,
    required this.label,
    required this.selected,
    required this.theme,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final _TrackVisualTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? theme.activeTabFill : OriginColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? theme.borderColor : OriginColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? theme.activeTabText : OriginColors.secondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodSwitchPill extends StatelessWidget {
  const _PeriodSwitchPill({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.softBg,
    required this.borderColor,
    this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final Color softBg;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4.5),
          decoration: BoxDecoration(
            color: selected ? softBg : OriginColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? borderColor : OriginColors.border,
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

class _MyHonorFooterBar extends StatelessWidget {
  const _MyHonorFooterBar({
    required this.summary,
    required this.playerCurrencyName,
    required this.providerCurrencyName,
  });

  final LiveLeaderboardRow summary;
  final String playerCurrencyName;
  final String providerCurrencyName;

  @override
  Widget build(BuildContext context) {
    final rankText =
        summary.publicRank > 0 ? '第 ${summary.publicRank} 名' : '暂未上榜';
    final metricText = summary.resolvedMetricText(
      trackCode: 'HONOR',
      playerCurrencyName: playerCurrencyName,
      providerCurrencyName: providerCurrencyName,
    );

    return DecoratedBox(
      key: const Key('live-leaderboard-my-summary'),
      decoration: const BoxDecoration(
        color: Color(0xFAFFFFFF),
        border: Border(top: BorderSide(color: OriginColors.goldBorder)),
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
                width: 36,
                height: 36,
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
                  Icons.workspace_premium_rounded,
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
                      summary.displayName.isNotEmpty
                          ? '${summary.displayName} · 我的排名'
                          : '我的王牌榜排名',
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
                      rankText,
                      style: const TextStyle(
                        color: RankingArtPalette.tycoonGoldBright,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (metricText.isNotEmpty)
                Text(
                  metricText,
                  style: const TextStyle(
                    color: RankingArtPalette.tycoonGold,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeaderboardRuleFootnote extends StatelessWidget {
  const _LeaderboardRuleFootnote({
    required this.text,
    required this.accent,
    required this.softBg,
    required this.borderColor,
  });

  final String text;
  final Color accent;
  final Color softBg;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: softBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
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

class _LeaderboardSkeletonBody extends StatelessWidget {
  const _LeaderboardSkeletonBody();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Container(
          height: 290,
          decoration: BoxDecoration(
            color: const Color(0xFFEAEEF4),
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        const SizedBox(height: 16),
        const _RankingListSkeleton(),
      ],
    );
  }
}

class _PodiumSkeleton extends StatelessWidget {
  const _PodiumSkeleton();

  static const _heights = [140.0, 162.0, 140.0];

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < _heights.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: _heights[i],
              decoration: BoxDecoration(
                color: const Color(0xFFEAEEF4),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RankingListSkeleton extends StatelessWidget {
  const _RankingListSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 6; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Container(
            height: 58,
            decoration: BoxDecoration(
              color: const Color(0xFFEAEEF4),
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ],
      ],
    );
  }
}
