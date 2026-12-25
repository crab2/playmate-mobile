import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../features/discovery/catalog_mappers.dart';
import '../features/ranking/live_leaderboard_models.dart';
import '../widgets/backdrop/backdrop_gyro_sample.dart';
import '../widgets/leaderboard/leaderboard_podium_stage.dart';
import '../widgets/leaderboard/leaderboard_track_theme.dart';
import '../widgets/origin_ui.dart';
import '../widgets/ranking_art_widgets.dart';
import '../widgets/twitch_discovery_ui.dart';
import 'companion_detail_screen.dart';

/// 在线俱乐部实时榜单详情页：
/// - 严格按服务端当前生效策略渲染榜种（王牌榜/星光榜/战报榜/勋章榜）与已开启周期（日榜/周榜/月榜）；
/// - 四个榜单各自拥有独立矢量美术、流光粒子动效与手机陀螺仪 3D 视差交互；
/// - 支持 Top 3 领奖台、第 4~10 名空席对齐、我的排名、手动刷新及陪玩主页跳转。
class LiveLeaderboardScreen extends StatefulWidget {
  const LiveLeaderboardScreen({
    super.key,
    this.initialSummary,
    this.initialTrackCode,
    this.initialPeriodType,
    this.gyroStream,
  });

  final LiveLeaderboardSummary? initialSummary;
  final String? initialTrackCode;
  final String? initialPeriodType;
  final Stream<BackdropGyroSample>? gyroStream;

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
    final trackTheme = LeaderboardTrackVisualTheme.of(selectedTrack.code);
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
            LeaderboardGyroHeroStage(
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
              gyroStream: widget.gyroStream,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [trackTheme.accent, trackTheme.secondaryAccent],
                    ),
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
  final LeaderboardTrackVisualTheme theme;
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
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color.alphaBlend(
                theme.softBg.withValues(alpha: 0.35),
                OriginColors.surface,
              ),
              OriginColors.surface,
            ],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Color.lerp(OriginColors.border, theme.borderColor, 0.42)!,
          ),
          boxShadow: [
            BoxShadow(
              color: theme.glowColor.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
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
                Container(
                  width: 3,
                  height: 26,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [theme.accent, theme.secondaryAccent],
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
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
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: theme.softBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: theme.borderColor.withValues(alpha: 0.72),
                      ),
                    ),
                    child: Text(
                      metricText.isNotEmpty ? metricText : '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: theme.accentDeep,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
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
