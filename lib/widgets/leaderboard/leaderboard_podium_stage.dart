import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/theme.dart';
import '../../features/ranking/live_leaderboard_models.dart';
import '../backdrop/backdrop_gyro_service.dart';
import '../ranking_art_widgets.dart';
import 'leaderboard_gyro_controller.dart';
import 'leaderboard_stage_painters.dart';
import 'leaderboard_track_theme.dart';

/// 四大榜单独立美术 + 手机陀螺仪 3D 视差交互 Hero 舞台。
/// - 手机端实时响应陀螺仪倾斜（[BackdropGyroService]），呈现 3D 透视微倾、多层矢量景深视差与全息金属折射；
/// - 桌面/指针端自动支持鼠标悬停微倾交互；
/// - 切榜与切周期触发全息扫光与前三名领奖台错峰弹升动效；
/// - 严格遵循无障碍减动效与前后台生命周期，不阻塞 `pumpAndSettle`。
class LeaderboardGyroHeroStage extends StatefulWidget {
  const LeaderboardGyroHeroStage({
    super.key,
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
    this.gyroStream,
  });

  final LiveLeaderboardStrategy strategy;
  final List<LiveLeaderboardTrack> tracks;
  final List<LiveLeaderboardPeriod> periods;
  final LiveLeaderboardTrack selectedTrack;
  final String activePeriod;
  final LiveLeaderboardBoard? board;
  final LeaderboardTrackVisualTheme theme;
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
  final Stream<BackdropGyroSample>? gyroStream;

  @override
  State<LeaderboardGyroHeroStage> createState() =>
      _LeaderboardGyroHeroStageState();
}

class _LeaderboardGyroHeroStageState extends State<LeaderboardGyroHeroStage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const _ambientPeriodMs = 11000.0;
  static const _restPhase = 0.18;

  late final LeaderboardGyroController _gyroController;
  late final AnimationController _switchController;
  late final Ticker _ambientTicker;
  late final ValueNotifier<double> _phaseNotifier;

  Duration? _lastTickElapsed;
  bool _appResumed = true;
  bool _disableAnimations = false;
  bool _tickerEnabled = true;

  bool get _isWidgetTestBinding => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _phaseNotifier = ValueNotifier<double>(_restPhase);
    _ambientTicker = createTicker(_handleAmbientTick);

    _gyroController = LeaderboardGyroController(
      vsync: this,
      gyroStream: widget.gyroStream,
    );

    _switchController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
      value: 1.0,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _gyroController.start();
      if (!_disableAnimations) {
        _switchController.forward(from: 0.0);
      }
      _syncAmbientTicker();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _tickerEnabled = TickerMode.of(context);
    _gyroController.setEnabled(!_disableAnimations && _appResumed);
    if (_disableAnimations) {
      _switchController.value = 1.0;
    }
    _syncAmbientTicker();
  }

  @override
  void didUpdateWidget(covariant LeaderboardGyroHeroStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final trackChanged =
        oldWidget.selectedTrack.code != widget.selectedTrack.code;
    final periodChanged = oldWidget.activePeriod != widget.activePeriod;
    final finishedLoading = oldWidget.loadingPeriod && !widget.loadingPeriod;

    if ((trackChanged || periodChanged || finishedLoading) &&
        !_disableAnimations) {
      _switchController.forward(from: 0.0);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _appResumed) return;
    _appResumed = resumed;
    _gyroController.setEnabled(!_disableAnimations && _appResumed);
    _syncAmbientTicker();
  }

  void _handleAmbientTick(Duration elapsed) {
    final previous = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (previous == null) return;
    final dtMs = (elapsed - previous).inMicroseconds / 1000.0;
    if (dtMs <= 0) return;
    _phaseNotifier.value =
        (_phaseNotifier.value + dtMs / _ambientPeriodMs) % 1.0;
  }

  void _syncAmbientTicker() {
    final shouldRun =
        !_isWidgetTestBinding &&
        !_disableAnimations &&
        _tickerEnabled &&
        _appResumed;
    if (shouldRun) {
      if (!_ambientTicker.isActive) {
        _lastTickElapsed = null;
        _ambientTicker.start();
      }
    } else {
      if (_ambientTicker.isActive) {
        _ambientTicker.stop(canceled: false);
        _lastTickElapsed = null;
      }
      if (_disableAnimations) {
        _phaseNotifier.value = _restPhase;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ambientTicker.dispose();
    _phaseNotifier.dispose();
    _switchController.dispose();
    _gyroController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final modeLabel = widget.strategy.isExactMode ? '实时成绩' : '荣誉等级';
    final subtitleText = (widget.board?.ruleSummary ?? '').trim().isNotEmpty
        ? widget.board!.ruleSummary.trim()
        : (widget.strategy.subtitle.trim().isNotEmpty
              ? widget.strategy.subtitle.trim()
              : '${defaultLeaderboardPeriodName(widget.activePeriod)}实时排行');

    return LayoutBuilder(
      builder: (context, constraints) {
        final stageWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 360.0;

        return MouseRegion(
          onHover: (event) {
            if (_disableAnimations || stageWidth <= 0) return;
            final nx = ((event.localPosition.dx / stageWidth) * 2 - 1).clamp(
              -1.0,
              1.0,
            );
            final ny = ((event.localPosition.dy / 340.0) * 2 - 1).clamp(
              -1.0,
              1.0,
            );
            _gyroController.updatePointerNormalized(Offset(nx, ny));
          },
          onExit: (_) => _gyroController.clearPointer(),
          child: ListenableBuilder(
            listenable: Listenable.merge([
              _gyroController,
              _switchController,
              _phaseNotifier,
            ]),
            builder: (context, _) {
              final tiltX = _disableAnimations ? 0.0 : _gyroController.tiltX;
              final tiltY = _disableAnimations ? 0.0 : _gyroController.tiltY;
              final energy = _disableAnimations ? 0.0 : _gyroController.energy;
              final phase = _phaseNotifier.value;
              final switchT = _switchController.value;

              // 克制而立体的 3D 陀螺仪透视倾角（±4.8° 以内，不晕眼且不影响触控）
              final tiltMatrix = Matrix4.identity()
                ..setEntry(3, 2, 0.00105)
                ..rotateX(-tiltY * 0.072)
                ..rotateY(tiltX * 0.088);

              return Transform(
                key: const Key('live-leaderboard-gyro-stage'),
                alignment: Alignment.center,
                transform: tiltMatrix,
                child: AnimatedContainer(
                  duration: _disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: theme.borderColor,
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: theme.glowColor.withValues(
                          alpha: (0.18 + energy * 0.14).clamp(0.0, 0.36),
                        ),
                        blurRadius: 22 + energy * 8,
                        offset: Offset(-tiltX * 6, 8 - tiltY * 4),
                      ),
                      const BoxShadow(
                        color: OriginColors.cardShadow,
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20.6),
                    child: Stack(
                      children: [
                        // Layer 1: 主题通透底图与柔光渐变
                        Positioned.fill(
                          child: ArtBackdropLayer(
                            asset: theme.stageAsset,
                            fallbackColors: theme.stageColors,
                            scrimColors: theme.stageScrimColors,
                            scrimStops: const [0, 0.52, 1],
                            imageOpacity: 0.12,
                          ),
                        ),
                        // Layer 2: 右上角大字英文斜体水印（随陀螺仪反向轻移）
                        Positioned(
                          right: -6 - tiltX * 10,
                          top: 4 - tiltY * 6,
                          child: IgnorePointer(
                            child: Text(
                              theme.watermark,
                              style: TextStyle(
                                color: theme.accent.withValues(alpha: 0.065),
                                fontSize: 34,
                                fontWeight: FontWeight.w900,
                                fontStyle: FontStyle.italic,
                                letterSpacing: 1.6,
                              ),
                            ),
                          ),
                        ),
                        // Layer 3: 四大榜单独立矢量艺术与粒子层
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              key: Key(
                                'live-leaderboard-art-${theme.variant.name}',
                              ),
                              painter: LeaderboardStageArtPainter(
                                theme: theme,
                                phase: phase,
                                tiltX: tiltX,
                                tiltY: tiltY,
                                energy: energy,
                              ),
                            ),
                          ),
                        ),
                        // Layer 4: 陀螺仪实时全息/金属折射光膜
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: LeaderboardHolographicSheenPainter(
                                theme: theme,
                                tiltX: tiltX,
                                tiltY: tiltY,
                                energy: energy,
                                sweepProgress: switchT,
                              ),
                            ),
                          ),
                        ),
                        // Layer 5: 舞台核心内容（标题徽标、榜种切换、周期切换、3D 领奖台）
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildHeader(
                                theme: theme,
                                modeLabel: modeLabel,
                                subtitleText: subtitleText,
                                phase: phase,
                                energy: energy,
                              ),
                              if (widget.tracks.length > 1) ...[
                                const SizedBox(height: 12),
                                _buildTrackTabs(),
                              ],
                              const SizedBox(height: 10),
                              _buildPeriodAndStatusRow(theme),
                              const SizedBox(height: 18),
                              if (widget.loadingPeriod)
                                const _PodiumSkeletonRow()
                              else
                                _buildPodiumRow(
                                  theme: theme,
                                  phase: phase,
                                  switchT: switchT,
                                  tiltX: tiltX,
                                  tiltY: tiltY,
                                  energy: energy,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildHeader({
    required LeaderboardTrackVisualTheme theme,
    required String modeLabel,
    required String subtitleText,
    required double phase,
    required double energy,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        LeaderboardEmblemOrb(
          theme: theme,
          phase: phase,
          energy: energy,
          size: 48,
        ),
        const SizedBox(width: 11),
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
                    widget.selectedTrack.name,
                    style: const TextStyle(
                      color: OriginColors.text,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.2,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7.5,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.84),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: Text(
                      '$modeLabel · TOP ${widget.strategy.topN}',
                      style: TextStyle(
                        color: theme.accentDeep,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (_gyroController.isInteractive)
                    _GyroLiveBadge(theme: theme, energy: energy),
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
    );
  }

  Widget _buildTrackTabs() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < widget.tracks.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            _LeaderboardTrackTabChip(
              key: Key('live-leaderboard-track-${widget.tracks[i].code}'),
              label: widget.tracks[i].name,
              selected: widget.tracks[i].code == widget.selectedTrack.code,
              theme: LeaderboardTrackVisualTheme.of(widget.tracks[i].code),
              onTap: () => widget.onSelectTrack(widget.tracks[i].code),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPeriodAndStatusRow(LeaderboardTrackVisualTheme theme) {
    return Row(
      children: [
        if (widget.periods.isNotEmpty)
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final period in widget.periods)
                  _LeaderboardPeriodPill(
                    key: Key('live-leaderboard-period-${period.code}'),
                    label: period.name,
                    selected: period.code == widget.activePeriod,
                    theme: theme,
                    onTap: widget.periods.length > 1
                        ? () => widget.onSelectPeriod(period.code)
                        : null,
                  ),
              ],
            ),
          ),
        if (widget.refreshing ||
            widget.refreshFailed ||
            widget.asOfText.isNotEmpty)
          GestureDetector(
            onTap: widget.refreshing ? null : widget.onRefresh,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.refreshFailed
                      ? Icons.error_outline_rounded
                      : Icons.schedule_rounded,
                  size: 12.5,
                  color: widget.refreshFailed
                      ? OriginColors.danger
                      : OriginColors.muted,
                ),
                const SizedBox(width: 3),
                Text(
                  widget.refreshing
                      ? '刷新中…'
                      : widget.refreshFailed
                      ? '刷新失败，点击重试'
                      : '截至 ${widget.asOfText}',
                  style: TextStyle(
                    color: widget.refreshFailed
                        ? OriginColors.danger
                        : OriginColors.muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPodiumRow({
    required LeaderboardTrackVisualTheme theme,
    required double phase,
    required double switchT,
    required double tiltX,
    required double tiltY,
    required double energy,
  }) {
    // 错峰弹升进度：NO.1 压轴弹升，NO.2/NO.3 左右呼应
    double rankProgress(int rank) {
      if (_disableAnimations) return 1.0;
      final start = switch (rank) {
        1 => 0.0,
        2 => 0.14,
        _ => 0.24,
      };
      final raw = ((switchT - start) / (1.0 - start)).clamp(0.0, 1.0);
      return Curves.easeOutBack.transform(raw).clamp(0.0, 1.08);
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final rank in const [2, 1, 3]) ...[
          if (rank != 2) const SizedBox(width: 8),
          Expanded(
            flex: rank == 1 ? 11 : 10,
            child: _LeaderboardPodiumCard(
              rank: rank,
              row: widget.rowsByRank[rank],
              trackCode: widget.selectedTrack.code,
              theme: theme,
              phase: phase,
              entranceProgress: rankProgress(rank),
              tiltX: tiltX,
              tiltY: tiltY,
              energy: energy,
              playerCurrencyName: widget.playerCurrencyName,
              providerCurrencyName: widget.providerCurrencyName,
              onTap: widget.rowsByRank[rank]?.canOpenPlaymateProfile == true
                  ? () => widget.onTapRow(widget.rowsByRank[rank]!)
                  : null,
            ),
          ),
        ],
      ],
    );
  }
}

class _LeaderboardPodiumCard extends StatelessWidget {
  const _LeaderboardPodiumCard({
    required this.rank,
    required this.row,
    required this.trackCode,
    required this.theme,
    required this.phase,
    required this.entranceProgress,
    required this.tiltX,
    required this.tiltY,
    required this.energy,
    required this.playerCurrencyName,
    required this.providerCurrencyName,
    this.onTap,
  });

  final int rank;
  final LiveLeaderboardRow? row;
  final String trackCode;
  final LeaderboardTrackVisualTheme theme;
  final double phase;
  final double entranceProgress;
  final double tiltX;
  final double tiltY;
  final double energy;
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

    // 前景领奖台随陀螺仪轻微悬浮位移（NO.1 景深最高）
    final depthFactor = isFirst ? 5.5 : 2.6;
    final parallaxOffset = Offset(tiltX * depthFactor, tiltY * (depthFactor * 0.6));
    final riseY = (1.0 - entranceProgress.clamp(0.0, 1.0)) * (isFirst ? 22.0 : 15.0);
    final opacity = entranceProgress.clamp(0.0, 1.0);
    final crownBob = math.sin(phase * math.pi * 2) * 2.2;

    final (medalLight, medalDeep) = RankingArtPalette.medalGradient(rank);
    final borderColor = isFirst
        ? theme.borderColor
        : Color.lerp(OriginColors.border, theme.borderColor, 0.35)!;

    final card = Transform.translate(
      offset: Offset(parallaxOffset.dx, parallaxOffset.dy + riseY),
      child: Opacity(
        opacity: opacity,
        child: Container(
          key: Key('live-podium-rank-$rank'),
          constraints: BoxConstraints(minHeight: isFirst ? 176 : 150),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isFirst ? theme.podiumTopColors : theme.podiumSideColors,
            ),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(16),
              bottom: Radius.circular(12),
            ),
            border: Border.all(
              color: borderColor,
              width: isFirst ? 1.5 : 1.05,
            ),
            boxShadow: [
              BoxShadow(
                color: isFirst
                    ? theme.glowColor.withValues(
                        alpha: (0.24 + energy * 0.14).clamp(0.0, 0.42),
                      )
                    : OriginColors.cardShadow,
                blurRadius: isFirst ? 18 : 10,
                offset: Offset(-tiltX * 3, isFirst ? 6 : 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(14.5),
              bottom: Radius.circular(10.5),
            ),
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                // 底部浮雕名次数字水印
                Positioned(
                  right: 5,
                  bottom: -8,
                  child: IgnorePointer(
                    child: Text(
                      '$rank',
                      style: TextStyle(
                        color: (isFirst ? theme.accent : medalDeep).withValues(
                          alpha: isFirst ? 0.085 : 0.055,
                        ),
                        fontSize: isFirst ? 56 : 46,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
                // NO.1 顶部微光折射条
                if (isFirst)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 3.0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            theme.accent.withValues(alpha: 0.15),
                            theme.glowColor,
                            Colors.white,
                            theme.secondaryAccent,
                            theme.accent.withValues(alpha: 0.15),
                          ],
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 12, 6, 9),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      SizedBox(
                        height: isFirst ? 66 : 50,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            // NO.1 头像背后的旋转主题光环
                            if (isFirst)
                              Transform.rotate(
                                angle: phase * math.pi * 2,
                                child: Container(
                                  width: 66,
                                  height: 66,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: SweepGradient(
                                      colors: [
                                        theme.glowColor.withValues(alpha: 0.0),
                                        theme.glowColor.withValues(alpha: 0.55),
                                        theme.secondaryAccent.withValues(
                                          alpha: 0.45,
                                        ),
                                        theme.glowColor.withValues(alpha: 0.0),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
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
                                  border: Border.all(
                                    color: medalLight.withValues(alpha: 0.65),
                                    width: 1.5,
                                  ),
                                ),
                                child: Icon(
                                  Icons.person_outline_rounded,
                                  size: isFirst ? 26 : 22,
                                  color: OriginColors.muted,
                                ),
                              ),
                            // NO.1 悬浮呼吸主题冠冕
                            if (isFirst)
                              Positioned(
                                top: -11 + crownBob,
                                child: Icon(
                                  theme.crownIcon,
                                  size: 18,
                                  color: theme.accent,
                                  shadows: [
                                    Shadow(
                                      color: theme.glowColor.withValues(
                                        alpha: 0.72,
                                      ),
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                              ),
                          ],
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
                          color: entry != null
                              ? OriginColors.text
                              : OriginColors.muted,
                          fontSize: isFirst ? 13.5 : 12,
                          fontWeight: entry != null
                              ? FontWeight.w900
                              : FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          gradient: entry != null && isFirst
                              ? LinearGradient(
                                  colors: [
                                    theme.softBg,
                                    Colors.white.withValues(alpha: 0.92),
                                  ],
                                )
                              : null,
                          color: entry != null
                              ? (isFirst ? null : theme.softBg)
                              : OriginColors.raised,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: entry != null
                                ? theme.borderColor
                                : OriginColors.border,
                          ),
                        ),
                        child: Text(
                          metricText != null && metricText.isNotEmpty
                              ? metricText
                              : '—',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: entry != null
                                ? theme.accentDeep
                                : OriginColors.muted,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (onTap == null) return card;
    return GestureDetector(onTap: onTap, child: card);
  }
}

class _LeaderboardTrackTabChip extends StatelessWidget {
  const _LeaderboardTrackTabChip({
    super.key,
    required this.label,
    required this.selected,
    required this.theme,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final LeaderboardTrackVisualTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          height: 35,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: theme.activeTabGradient,
                  )
                : null,
            color: selected ? null : Colors.white.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? theme.activeTabBorder : OriginColors.border,
              width: selected ? 1.2 : 1.0,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: theme.glowColor.withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                theme.emblemIcon,
                size: 14,
                color: selected ? theme.activeTabText : theme.accent,
              ),
              const SizedBox(width: 4.5),
              Text(
                label,
                style: TextStyle(
                  color: selected ? theme.activeTabText : OriginColors.secondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeaderboardPeriodPill extends StatelessWidget {
  const _LeaderboardPeriodPill({
    super.key,
    required this.label,
    required this.selected,
    required this.theme,
    this.onTap,
  });

  final String label;
  final bool selected;
  final LeaderboardTrackVisualTheme theme;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11.5, vertical: 4.5),
          decoration: BoxDecoration(
            color: selected
                ? Colors.white.withValues(alpha: 0.96)
                : Colors.white.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? theme.accent : OriginColors.border,
              width: selected ? 1.25 : 1.0,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: theme.glowColor.withValues(alpha: 0.18),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? theme.accentDeep : OriginColors.secondary,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _GyroLiveBadge extends StatelessWidget {
  const _GyroLiveBadge({required this.theme, required this.energy});

  final LeaderboardTrackVisualTheme theme;
  final double energy;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('live-leaderboard-gyro-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: theme.softBg.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.screen_rotation_alt_rounded,
            size: 10.5,
            color: theme.accentDeep,
          ),
          const SizedBox(width: 2.5),
          Text(
            '3D',
            style: TextStyle(
              color: theme.accentDeep,
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _PodiumSkeletonRow extends StatelessWidget {
  const _PodiumSkeletonRow();

  static const _heights = [144.0, 170.0, 144.0];

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < _heights.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            flex: i == 1 ? 11 : 10,
            child: Container(
              height: _heights[i],
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: OriginColors.border),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
