import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum _BlackHolePhase { idle, pulling, refreshing, collapsing }

/// 参考 Gargantua 物理黑洞视觉的宇宙星云色板：
/// - 蓝移侧：白炽光子环 → 冰蓝等离子 → 深邃钴蓝/靛蓝多层引力透镜细纹；
/// - 红移侧：黑曜石尘埃带遮挡下方，透出炽橙琥珀-暗绯红对侧透镜弧与暗锈红星云。
abstract final class _BlackHolePalette {
  static const voidAbyss = Color(0xFF02040A);
  static const cosmicDeep = Color(0xFF060B18);
  static const dustLane = Color(0xFF050812);
  static const whiteHot = Color(0xFFFFFFFF);
  static const emberGlow = Color(0xFFFFE0BE);
  static const emberOrange = Color(0xFFFF7D3A);
  static const crimsonDust = Color(0xFF962518);
  static const rustHaze = Color(0xFF421214);
  static const violetMist = Color(0xFF6B5CE7);
}

/// 找陪玩各子频道专属的黑洞偏色方案：
/// - 客服：深空蓝偏色
/// - 服务：翡翠绿偏色
/// - 陪玩：星云紫偏色
abstract final class BlackHoleRefreshTones {
  static const supportAccent = Color(0xFF96CAFF);
  static const supportSecondary = Color(0xFF2855C4);

  static const serviceAccent = Color(0xFF86FFAE);
  static const serviceSecondary = Color(0xFF137A48);

  static const companionAccent = Color(0xFFD5B5FF);
  static const companionSecondary = Color(0xFF5D26B8);
}

/// 找陪玩模块专属「黑洞下拉刷新」容器：
/// - 阶段 1（开始下拉）：水平白炽-等离子相对论裂隙撕开，视界核心微张；
/// - 阶段 2（下拉到底 / 刷新中）：展开完整多纹引力透镜黑洞，前景尘埃-亮色吸积带斜切纯黑视界，底部透出橙红红移弧；
/// - 阶段 3（刷新完成 / 松手）：纵轴向内坍缩为刺目白炽奇点与扩散脉冲波后归于寂灭（全程无文字干扰）。
class BlackHolePullToRefresh extends StatefulWidget {
  const BlackHolePullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.accentColor = BlackHoleRefreshTones.supportAccent,
    this.secondaryColor = BlackHoleRefreshTones.supportSecondary,
    this.triggerDistance = 94.0,
    this.maxPullDistance = 152.0,
    this.enabled = true,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final Color accentColor;
  final Color secondaryColor;
  final double triggerDistance;
  final double maxPullDistance;
  final bool enabled;

  @override
  State<BlackHolePullToRefresh> createState() => _BlackHolePullToRefreshState();
}

class _BlackHolePullToRefreshState extends State<BlackHolePullToRefresh>
    with TickerProviderStateMixin {
  late final AnimationController _spinController;
  late final AnimationController _settleController;
  late final AnimationController _collapseController;

  _BlackHolePhase _phase = _BlackHolePhase.idle;
  double _pullDistance = 0.0;
  bool _userDragging = false;
  bool _armedHaptic = false;

  double _settleStartHeight = 0.0;
  double _settleStartPull = 0.0;
  double _collapseStartHeight = 0.0;
  double _collapseStartPull = 0.0;
  double _spinAccum = 0.0;
  double _lastSpinTick = 0.0;
  int _refreshToken = 0;

  static const double _refreshStageHeight = 148.0;
  static const double _refreshOpenProgress = 1.08;

  double get _pullRatio =>
      (widget.triggerDistance <= 0
              ? 0.0
              : _pullDistance / widget.triggerDistance)
          .clamp(0.0, 1.50);

  double get _currentHeight {
    switch (_phase) {
      case _BlackHolePhase.idle:
        return 0.0;
      case _BlackHolePhase.pulling:
        return (_pullDistance * 1.24).clamp(0.0, 164.0);
      case _BlackHolePhase.refreshing:
        if (_settleController.isAnimating) {
          final t = Curves.easeOutCubic.transform(_settleController.value);
          return ui.lerpDouble(_settleStartHeight, _refreshStageHeight, t)!;
        }
        return _refreshStageHeight;
      case _BlackHolePhase.collapsing:
        final t = _collapseController.value.clamp(0.0, 1.0);
        // 先留足奇点坍缩与脉冲消散空间，再以零速度余弦曲线丝滑收拢至 0
        final eased = math.pow(t, 1.65).toDouble();
        final factor = 0.5 * (1.0 + math.cos(math.pi * eased));
        return _collapseStartHeight * factor;
    }
  }

  double get _currentOpenProgress {
    switch (_phase) {
      case _BlackHolePhase.idle:
        return 0.0;
      case _BlackHolePhase.pulling:
        return _pullRatio;
      case _BlackHolePhase.refreshing:
        if (_settleController.isAnimating) {
          final t = Curves.easeOutCubic.transform(_settleController.value);
          return ui.lerpDouble(_settleStartPull, _refreshOpenProgress, t)!;
        }
        return _refreshOpenProgress;
      case _BlackHolePhase.collapsing:
        return _collapseStartPull;
    }
  }

  @override
  void initState() {
    super.initState();
    _spinController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1800),
        )..addListener(() {
          final value = _spinController.value;
          final delta = value >= _lastSpinTick
              ? value - _lastSpinTick
              : (1.0 - _lastSpinTick) + value;
          _lastSpinTick = value;
          _spinAccum += delta;
        });
    _settleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _collapseController =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 640),
          )
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted) {
              setState(() {
                _phase = _BlackHolePhase.idle;
                _pullDistance = 0.0;
                _collapseStartHeight = 0.0;
                _collapseStartPull = 0.0;
              });
            }
          });
  }

  @override
  void dispose() {
    _refreshToken++;
    _spinController.dispose();
    _settleController.dispose();
    _collapseController.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (!widget.enabled || notification.metrics.axis != Axis.vertical) {
      return false;
    }

    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null &&
          _phase != _BlackHolePhase.refreshing) {
        _userDragging = true;
        _armedHaptic = false;
      }
      return false;
    }

    if (notification is OverscrollNotification) {
      if (_phase == _BlackHolePhase.refreshing) return false;
      final isTopEdge =
          notification.metrics.pixels <=
          notification.metrics.minScrollExtent + 0.5;
      if (isTopEdge &&
          notification.overscroll < 0 &&
          (notification.dragDetails != null || _userDragging)) {
        _applyPullDelta(-notification.overscroll * 0.62);
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      if (_phase == _BlackHolePhase.refreshing) return false;
      final pixels = notification.metrics.pixels;
      if (pixels < notification.metrics.minScrollExtent &&
          (notification.dragDetails != null || _userDragging)) {
        final bouncePull =
            (notification.metrics.minScrollExtent - pixels) * 0.88;
        _setPullDistance(bouncePull);
      } else if (_phase == _BlackHolePhase.pulling &&
          _pullDistance > 0 &&
          notification.dragDetails != null &&
          (notification.scrollDelta ?? 0) > 0) {
        _applyPullDelta(-(notification.scrollDelta ?? 0) * 0.8);
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      _finishDrag();
    }
    return false;
  }

  void _applyPullDelta(double delta) {
    final base = _phase == _BlackHolePhase.collapsing
        ? (_currentHeight / 1.24).clamp(0.0, widget.maxPullDistance)
        : _pullDistance;
    _setPullDistance(base + delta);
  }

  void _setPullDistance(double rawDistance) {
    final clamped = rawDistance.clamp(0.0, widget.maxPullDistance);
    if (clamped <= 0.5 && _phase == _BlackHolePhase.idle) return;

    if (_collapseController.isAnimating) {
      _collapseController.stop();
    }

    final crossed = clamped >= widget.triggerDistance;
    if (crossed && !_armedHaptic) {
      _armedHaptic = true;
      HapticFeedback.mediumImpact();
    } else if (!crossed &&
        _armedHaptic &&
        clamped < widget.triggerDistance * 0.85) {
      _armedHaptic = false;
    }

    setState(() {
      _pullDistance = clamped;
      _phase = clamped > 0.5 ? _BlackHolePhase.pulling : _BlackHolePhase.idle;
    });
  }

  void _finishDrag() {
    _userDragging = false;
    if (_phase != _BlackHolePhase.pulling) return;

    if (_pullDistance >= widget.triggerDistance) {
      _beginRefresh();
    } else if (_pullDistance > 0.5) {
      _beginCollapse(fromHeight: _currentHeight, fromPull: _pullRatio);
    } else {
      setState(() {
        _phase = _BlackHolePhase.idle;
        _pullDistance = 0.0;
      });
    }
  }

  Future<void> _beginRefresh() async {
    final token = ++_refreshToken;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    HapticFeedback.lightImpact();

    _settleStartHeight = _currentHeight;
    _settleStartPull = _pullRatio;

    setState(() {
      _phase = _BlackHolePhase.refreshing;
      _pullDistance = widget.triggerDistance;
    });

    if (!disableAnimations) {
      _lastSpinTick = _spinController.value;
      if (_spinController.value == 0.0) {
        _spinAccum += 0.01;
      }
      _spinController.repeat();
      _settleController.forward(from: 0);
    }

    try {
      if (disableAnimations) {
        await widget.onRefresh();
      } else {
        await Future.wait([
          widget.onRefresh(),
          Future<void>.delayed(const Duration(milliseconds: 360)),
        ]);
      }
    } catch (_) {
      // 刷新异常由调用方展示提示，此处确保黑洞动效稳定进入坍缩寂灭
    }

    if (!mounted || token != _refreshToken) return;
    _settleController.stop();
    final collapseFromHeight = _currentHeight;
    final collapseFromPull = _currentOpenProgress;
    _spinController.stop();
    _beginCollapse(fromHeight: collapseFromHeight, fromPull: collapseFromPull);
  }

  void _beginCollapse({required double fromHeight, required double fromPull}) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations || fromHeight <= 1.0) {
      _settleController.stop();
      _collapseController.stop();
      setState(() {
        _phase = _BlackHolePhase.idle;
        _pullDistance = 0.0;
        _collapseStartHeight = 0.0;
        _collapseStartPull = 0.0;
      });
      return;
    }

    final normalizedPull = fromPull.clamp(0.05, 1.3);
    _collapseController.duration = Duration(
      milliseconds: (320 + 320 * normalizedPull.clamp(0.0, 1.0)).round(),
    );
    setState(() {
      _phase = _BlackHolePhase.collapsing;
      _collapseStartHeight = fromHeight;
      _collapseStartPull = normalizedPull;
    });
    _collapseController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Column(
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([
              _spinController,
              _settleController,
              _collapseController,
            ]),
            builder: (context, _) {
              final height = _currentHeight;
              if (height <= 0.5 && _phase == _BlackHolePhase.idle) {
                return const SizedBox.shrink();
              }
              final collapseProgress = _phase == _BlackHolePhase.collapsing
                  ? _collapseController.value
                  : 0.0;
              final openProgress = _currentOpenProgress;

              return ClipRect(
                child: SizedBox(
                  key: const Key('black-hole-refresh-stage'),
                  height: height,
                  width: double.infinity,
                  child: CustomPaint(
                    key: const Key('black-hole-refresh-canvas'),
                    painter: BlackHolePainter(
                      openProgress: openProgress,
                      collapseProgress: collapseProgress,
                      spinPhase: _spinAccum,
                      isRefreshing: _phase == _BlackHolePhase.refreshing,
                      accentColor: widget.accentColor,
                      secondaryColor: widget.secondaryColor,
                    ),
                  ),
                ),
              );
            },
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}

/// 绘制多层次引力透镜星体黑洞（Gargantua 风格）：
/// 1. 深邃夜空幕布与顶底无缝消融边界，带蓝移钴蓝上晕与红移锈红下雾；
/// 2. 上半区高能蓝白爱因斯坦透镜穹顶（多层同心丝状光纹沿肩部顺滑汇聚向左右吸积尾翼）；
/// 3. 下半区被前景尘埃遮蔽的红移炽橙-绯红对侧透镜弧；
/// 4. 纯黑视界阴影球体与贴边白炽光子环；
/// 5. 斜穿黑洞前方的暗黑尘埃走廊与动态流转的蓝白前景吸积丝带；
/// 6. 坍缩期纵向收束并绽放冰白奇点脉冲后寂灭。
class BlackHolePainter extends CustomPainter {
  const BlackHolePainter({
    required this.openProgress,
    required this.collapseProgress,
    required this.spinPhase,
    required this.isRefreshing,
    required this.accentColor,
    required this.secondaryColor,
  });

  final double openProgress;
  final double collapseProgress;
  final double spinPhase;
  final bool isRefreshing;
  final Color accentColor;
  final Color secondaryColor;

  Color get _midPlasma => Color.lerp(secondaryColor, accentColor, 0.56)!;

  Color get _frostHighlight =>
      Color.lerp(accentColor, _BlackHolePalette.whiteHot, 0.55)!;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final cx = size.width * 0.50;
    final cy = size.height * 0.50;
    final center = Offset(cx, cy);

    final pullT = Curves.easeOutCubic.transform(openProgress.clamp(0.0, 1.0));
    final overPull = (openProgress - 1.0).clamp(0.0, 0.50);

    // 从无到有：横向裂隙与核心半径由 0 丝滑撕开并生长，避免低高度时整块裁切生硬出现
    final emergeAlpha = Curves.easeOutCubic.transform(
      (openProgress / 0.28).clamp(0.0, 1.0),
    );
    final riftSpread = Curves.easeOutCubic.transform(
      (openProgress / 0.65).clamp(0.0, 1.0),
    );
    final coreGrow = Curves.easeOutQuad.transform(
      (openProgress / 0.45).clamp(0.0, 1.0),
    );

    // 从有到无：先向内坍缩旋入奇点并完成脉冲淡出，再由容器空窗无声合拢
    final cRaw = collapseProgress.clamp(0.0, 1.0);
    final implodeT = Curves.easeInOutCubic.transform(
      (cRaw / 0.72).clamp(0.0, 1.0),
    );
    final rxCollapse = Curves.easeInCubic.transform(
      (cRaw / 0.76).clamp(0.0, 1.0),
    );
    final bodyFade = Curves.easeInOutCubic.transform(
      ((cRaw - 0.42) / 0.44).clamp(0.0, 1.0),
    );
    final backdropFade = Curves.easeOutQuad.transform(
      (cRaw / 0.68).clamp(0.0, 1.0),
    );

    final heightBackdropFactor = ((size.height - 14.0) / 56.0).clamp(0.0, 1.0);
    final globalAlpha = emergeAlpha * (1.0 - bodyFade);
    final singularityStrength = ((openProgress - 0.35) / 0.65).clamp(0.0, 1.0);
    final singularityVisible = cRaw > 0.20 && cRaw < 0.94 && singularityStrength > 0.02;
    if (globalAlpha <= 0.005 && !singularityVisible) return;

    final flowPhase = spinPhase * math.pi * 2 + openProgress * 1.15 + implodeT * 2.6;
    final aspectLift = math.pow(pullT, 1.90).toDouble();

    final baseR = (38.5 * coreGrow + overPull * 5.0).clamp(0.0, 44.0);
    final rx = baseR *
        (1.26 - aspectLift * 0.20) *
        (1.0 - rxCollapse * 0.96);
    final ry = (baseR * (0.06 + aspectLift * 0.89)) *
        (1.0 - implodeT * 0.96) *
        (1.0 - bodyFade);
    final wingSpan =
        ((size.width * 0.31) + pullT * (size.width * 0.21)) *
        riftSpread *
        (1.0 - implodeT * 0.92);
    final tilt = -0.095 * (1.0 - implodeT * 0.75);

    // 1. 宇宙深空双侧极光幕布（随视窗高度渐显渐隐，杜绝矩形硬边）
    final backdropAlpha =
        emergeAlpha * heightBackdropFactor * (1.0 - backdropFade);
    if (backdropAlpha > 0.008) {
      _paintCosmicBackdrop(
        canvas,
        size,
        center: center,
        rx: rx,
        ry: ry,
        tilt: tilt,
        globalAlpha: backdropAlpha,
        flattenT: implodeT,
      );
    }

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(tilt);

    if (globalAlpha > 0.008) {
      // 2. 下半区红移暗锈星云与对侧橙红光子弧（位于黑洞球体与前景吸积带后方）
      _paintRedshiftedCounterHemisphere(
        canvas,
        rx: rx,
        ry: ry,
        wingSpan: wingSpan,
        pullT: pullT,
        flattenT: implodeT,
        globalAlpha: globalAlpha,
        flowPhase: flowPhase,
      );

      // 3. 上半区蓝移爱因斯坦透镜穹顶（多层同心丝状弧线 + 体积冷光晕）
      _paintBlueshiftedLensingDome(
        canvas,
        rx: rx,
        ry: ry,
        wingSpan: wingSpan,
        pullT: pullT,
        flattenT: implodeT,
        globalAlpha: globalAlpha,
        flowPhase: flowPhase,
      );

      // 4. 绝对纯黑事件视界阴影 + 贴边白炽光子环（平滑淡出，无阈值跳变）
      if (rx > 0.4 && ry > 0.3) {
        final horizonAlpha =
            globalAlpha * (ry / 1.8).clamp(0.0, 1.0) * (1.0 - implodeT * 0.45);
        if (horizonAlpha > 0.008) {
          _paintEventHorizonShadow(
            canvas,
            rx: rx,
            ry: ry,
            pullT: pullT,
            flattenT: implodeT,
            globalAlpha: horizonAlpha,
          );
        }
      }

      // 5. 斜切黑洞正前方的吸积尘埃走廊与流动等离子丝带
      if (wingSpan > 1.5) {
        _paintForegroundAccretionBelt(
          canvas,
          rx: rx,
          ry: ry,
          wingSpan: wingSpan,
          pullT: pullT,
          flattenT: implodeT,
          globalAlpha: globalAlpha,
          flowPhase: flowPhase,
        );
      }
    }

    // 6. 坍缩期中心奇点闪耀与脉冲消散（在容器完全闭合前已淡出至零透明）
    if (singularityVisible) {
      _paintCollapseSingularity(
        canvas,
        collapseProgress: cRaw,
        strength: singularityStrength,
      );
    }

    canvas.restore();
  }

  void _paintCosmicBackdrop(
    Canvas canvas,
    Size size, {
    required Offset center,
    required double rx,
    required double ry,
    required double tilt,
    required double globalAlpha,
    required double flattenT,
  }) {
    final rect = Offset.zero & size;
    final fadeAlpha = globalAlpha * (1.0 - flattenT * 0.42);
    final upOffset = Offset(-math.sin(tilt), math.cos(tilt));

    canvas.saveLayer(rect, Paint());

    canvas.drawRect(
      rect,
      Paint()
        ..color = Color.lerp(
          _BlackHolePalette.cosmicDeep,
          secondaryColor,
          0.16,
        )!.withValues(alpha: 0.74 * fadeAlpha),
    );

    // 上半穹顶深邃频道偏色光幕
    final blueCenter = center - upOffset * (ry * 0.55 + 6.0);
    final blueAlignment = Alignment(
      ((blueCenter.dx / size.width) * 2 - 1).clamp(-1.0, 1.0),
      ((blueCenter.dy / size.height) * 2 - 1).clamp(-1.0, 1.0),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: blueAlignment,
          radius: 1.05,
          colors: [
            _midPlasma.withValues(alpha: 0.34 * fadeAlpha),
            secondaryColor.withValues(alpha: 0.36 * fadeAlpha),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(rect),
    );

    // 下半背侧暖锈橙-绯红星云暗雾
    final rustCenter = center + upOffset * (ry * 0.72 + 12.0);
    final rustAlignment = Alignment(
      ((rustCenter.dx / size.width) * 2 - 1 - 0.08).clamp(-1.0, 1.0),
      ((rustCenter.dy / size.height) * 2 - 1).clamp(-1.0, 1.0),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: rustAlignment,
          radius: 0.85,
          colors: [
            _BlackHolePalette.crimsonDust.withValues(alpha: 0.18 * fadeAlpha),
            _BlackHolePalette.rustHaze.withValues(alpha: 0.16 * fadeAlpha),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(rect),
    );

    // 非均匀分布的遥远深空微星尘（采用伪随机哈希避免规则排列感）
    final speckPaint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 1; i <= 20; i++) {
      final h1 = (math.sin(i * 127.1 + 31.7) * 43758.5453).abs() % 1.0;
      final h2 = (math.sin(i * 269.5 + 183.3) * 29432.1789).abs() % 1.0;
      final h3 = (math.sin(i * 419.2 + 71.9) * 18923.4123).abs() % 1.0;
      final px = h1 * size.width;
      final py = (0.08 + h2 * 0.84) * size.height;
      final dist = (Offset(px, py) - center).distance;
      if (dist < rx * 1.25) continue;
      final dotAlpha = (0.07 + h3 * 0.11) * fadeAlpha;
      speckPaint
        ..color = (i % 5 == 0
                ? _BlackHolePalette.emberGlow
                : _frostHighlight)
            .withValues(alpha: dotAlpha)
        ..strokeWidth = 0.7 + h3 * 0.5;
      canvas.drawCircle(Offset(px, py), 0.45 + h3 * 0.45, speckPaint);
    }

    // 顶底渐隐消融遮罩，使深空星云柔和融进列表背景
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: [0.0, 0.14, 0.86, 1.0],
        ).createShader(rect),
    );

    canvas.restore();
  }

  void _paintRedshiftedCounterHemisphere(
    Canvas canvas, {
    required double rx,
    required double ry,
    required double wingSpan,
    required double pullT,
    required double flattenT,
    required double globalAlpha,
    required double flowPhase,
  }) {
    final ryFade = ((ry - 0.5) / 3.5).clamp(0.0, 1.0);
    final counterAlpha =
        globalAlpha * (0.35 + pullT * 0.65) * (1.0 - flattenT * 0.75) * ryFade;
    if (counterAlpha <= 0.01 || ry <= 0.5 || wingSpan <= 1.0) return;

    final lowerSpan = math.max(rx * 1.18, wingSpan * 0.72);

    final counterMist = Color.lerp(
      _BlackHolePalette.violetMist,
      secondaryColor,
      0.45,
    )!;
    // 暗锈橙红烟雾体积辉光
    final smokeArch = _buildPinchedArchPath(
      rx: rx * 1.08,
      ry: ry * 0.92,
      span: lowerSpan,
      upper: false,
      shoulderAngle: 0.44,
    );
    canvas.drawPath(
      smokeArch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10.0 + pullT * 8.0
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(
          Offset(-lowerSpan * 0.75, 0),
          Offset(lowerSpan * 0.75, ry * 0.9),
          [
            Colors.transparent,
            counterMist.withValues(alpha: 0.22 * counterAlpha),
            _BlackHolePalette.crimsonDust.withValues(alpha: 0.44 * counterAlpha),
            _BlackHolePalette.rustHaze.withValues(alpha: 0.28 * counterAlpha),
            Colors.transparent,
          ],
          const [0.0, 0.25, 0.50, 0.76, 1.0],
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // 多条红移橙红-偏色微弧丝纹（带有轻羽化以模拟热等离子暗晕）
    for (var k = 0; k < 3; k++) {
      final scale = 0.97 + k * 0.092;
      final subArch = _buildPinchedArchPath(
        rx: rx * scale,
        ry: ry * (0.85 + k * 0.085),
        span: lowerSpan * (0.94 - k * 0.06),
        upper: false,
        shoulderAngle: 0.44,
      );
      final tint = k == 0
          ? _BlackHolePalette.emberOrange
          : (k == 1 ? _BlackHolePalette.crimsonDust : counterMist);
      final shimmer = 0.85 + 0.15 * math.sin(flowPhase + k * 1.1);
      canvas.drawPath(
        subArch,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = k == 0 ? 2.1 : 1.1
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(
            Offset(-lowerSpan * 0.65, 0),
            Offset(lowerSpan * 0.65, 0),
            [
              Colors.transparent,
              tint.withValues(alpha: (k == 0 ? 0.94 : 0.44) * counterAlpha * shimmer),
              (k == 0 ? _BlackHolePalette.emberGlow : tint).withValues(
                alpha: (k == 0 ? 0.96 : 0.38) * counterAlpha * shimmer,
              ),
              _BlackHolePalette.crimsonDust.withValues(
                alpha: 0.40 * counterAlpha,
              ),
              Colors.transparent,
            ],
            const [0.0, 0.30, 0.48, 0.74, 1.0],
          )
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            k == 0 ? 1.6 : 0.85,
          ),
      );
    }
  }

  void _paintBlueshiftedLensingDome(
    Canvas canvas, {
    required double rx,
    required double ry,
    required double wingSpan,
    required double pullT,
    required double flattenT,
    required double globalAlpha,
    required double flowPhase,
  }) {
    final domeAlpha = globalAlpha * (1.0 - flattenT * 0.30);

    // 3a. 宽幅频道主色体积晕（随开合平滑缩放，避免初始帧或收尾帧溢界硬切）
    final domeScale = (0.28 + 0.72 * pullT) * (1.0 - flattenT * 0.45);
    final outerGlowArch = _buildPinchedArchPath(
      rx: rx * 1.18,
      ry: math.max(ry * 1.24, 1.2),
      span: math.max(wingSpan, 2.0),
      upper: true,
      shoulderAngle: 0.38,
    );
    canvas.drawPath(
      outerGlowArch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (18.0 + pullT * 18.0) * domeScale
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(
          Offset(-wingSpan, 0),
          Offset(wingSpan, 0),
          [
            Colors.transparent,
            secondaryColor.withValues(alpha: 0.48 * domeAlpha),
            _midPlasma.withValues(alpha: 0.84 * domeAlpha),
            accentColor.withValues(alpha: 0.92 * domeAlpha),
            _midPlasma.withValues(alpha: 0.78 * domeAlpha),
            secondaryColor.withValues(alpha: 0.42 * domeAlpha),
            Colors.transparent,
          ],
          const [0.0, 0.18, 0.36, 0.52, 0.68, 0.84, 1.0],
        )
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          (18.0 * domeScale).clamp(2.0, 18.0),
        ),
    );

    // 3b. 同心多层丝滑引力透镜光纹（共 7 道，从紧贴视界的白炽核心向外逐步稀薄过渡）
    const layerCount = 7;
    for (var k = layerCount - 1; k >= 0; k--) {
      final frac = k / (layerCount - 1);
      final kScale = 1.015 + k * 0.072 * (0.4 + 0.6 * pullT);
      final kWing = wingSpan * (1.0 - k * 0.048);
      final path = _buildPinchedArchPath(
        rx: rx * kScale,
        ry: math.max(ry * (1.015 + k * 0.076 * (0.35 + 0.65 * pullT)), 1.0),
        span: kWing,
        upper: true,
        shoulderAngle: 0.36,
      );

      final wave = 0.88 + 0.12 * math.sin(flowPhase * 1.4 - k * 0.85);
      final layerOpacity =
          (1.0 - frac * 0.72) * domeAlpha * wave * (0.55 + pullT * 0.45);
      final midColor = Color.lerp(
        _BlackHolePalette.whiteHot,
        _midPlasma,
        frac * 0.92,
      )!;
      final flankColor = Color.lerp(
        accentColor,
        secondaryColor,
        frac,
      )!;

      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (2.3 - frac * 1.1).clamp(1.0, 2.4)
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(
            Offset(-kWing, 0),
            Offset(kWing, 0),
            [
              Colors.transparent,
              flankColor.withValues(alpha: 0.32 * layerOpacity),
              midColor.withValues(alpha: 0.88 * layerOpacity),
              (k <= 1 ? _BlackHolePalette.whiteHot : _frostHighlight)
                  .withValues(alpha: layerOpacity),
              midColor.withValues(alpha: 0.86 * layerOpacity),
              flankColor.withValues(alpha: 0.30 * layerOpacity),
              Colors.transparent,
            ],
            const [0.0, 0.18, 0.36, 0.53, 0.68, 0.84, 1.0],
          )
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            k == 0 ? 1.5 : 0.95,
          ),
      );
    }
  }

  void _paintEventHorizonShadow(
    Canvas canvas, {
    required double rx,
    required double ry,
    required double pullT,
    required double flattenT,
    required double globalAlpha,
  }) {
    final shadowRect = Rect.fromCenter(
      center: Offset.zero,
      width: rx * 2,
      height: ry * 2,
    );

    // 绝对黑洞核心填充，仅贴近上缘留极薄频道偏色内散射，使下方靠近吸积带处深邃纯粹
    final innerRimColor = Color.lerp(
      _BlackHolePalette.voidAbyss,
      secondaryColor,
      0.28,
    )!;
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(0, ry * 0.22),
          math.max(rx, ry),
          [
            _BlackHolePalette.voidAbyss.withValues(alpha: globalAlpha),
            _BlackHolePalette.voidAbyss.withValues(alpha: globalAlpha),
            innerRimColor.withValues(alpha: 0.92 * globalAlpha),
          ],
          const [0.0, 0.82, 1.0],
        ),
    );

    // 贴合视界上缘的锋利白炽光子环（向下微延至尘埃带后方实现零断层衔接）
    final ringFade = (1.0 - flattenT * 0.78) * (0.40 + pullT * 0.60);
    canvas.drawArc(
      shadowRect,
      -math.pi * 1.03,
      math.pi * 1.06,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4 * ringFade + 1.1
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(
          Offset(-rx, 0),
          Offset(rx, -ry),
          [
            _midPlasma.withValues(alpha: 0.44 * ringFade * globalAlpha),
            accentColor.withValues(alpha: 0.92 * ringFade * globalAlpha),
            _BlackHolePalette.whiteHot.withValues(alpha: 0.98 * ringFade * globalAlpha),
            _frostHighlight.withValues(alpha: 0.88 * ringFade * globalAlpha),
          ],
          const [0.0, 0.25, 0.56, 1.0],
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8),
    );
    canvas.drawArc(
      shadowRect,
      -math.pi * 1.01,
      math.pi * 1.02,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.75 * ringFade + 0.6
        ..strokeCap = StrokeCap.round
        ..color = _BlackHolePalette.whiteHot.withValues(
          alpha: 0.96 * ringFade * globalAlpha,
        ),
    );
  }

  void _paintForegroundAccretionBelt(
    Canvas canvas, {
    required double rx,
    required double ry,
    required double wingSpan,
    required double pullT,
    required double flattenT,
    required double globalAlpha,
    required double flowPhase,
  }) {
    final beltSpan = wingSpan * 1.03;
    final beltY = ry * 0.11 * (1.0 - flattenT);
    final beltHalfH =
        math.max(2.4, ry * 0.22) * (1.0 - flattenT * 0.74);

    // 5a. 斜切穿过黑洞正前方的暗黑尘埃遮蔽带（造成“前景吸积带遮断半圆阴影”的标志性层次）
    final dustPath = Path()
      ..moveTo(-beltSpan, beltY)
      ..quadraticBezierTo(0, beltY - beltHalfH * 1.15, beltSpan, beltY)
      ..quadraticBezierTo(0, beltY + beltHalfH * 1.25, -beltSpan, beltY)
      ..close();

    canvas.drawPath(
      dustPath,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-beltSpan, beltY),
          Offset(beltSpan, beltY),
          [
            Colors.transparent,
            _BlackHolePalette.dustLane.withValues(alpha: 0.86 * globalAlpha),
            _BlackHolePalette.voidAbyss.withValues(alpha: 0.96 * globalAlpha),
            _BlackHolePalette.dustLane.withValues(alpha: 0.88 * globalAlpha),
            Colors.transparent,
          ],
          const [0.0, 0.24, 0.50, 0.76, 1.0],
        ),
    );

    // 5b. 前景高速绕行的冰白-天蓝丝带群（与上方爱因斯坦穹顶形成 3D 前后交错感）
    final streakOffsets = const [-0.55, -0.15, 0.30, 0.68];
    for (var i = 0; i < streakOffsets.length; i++) {
      final yOffset = beltY + beltHalfH * streakOffsets[i];
      final arcBow = beltHalfH * (streakOffsets[i] < 0 ? -0.32 : 0.28);
      final ribbonPath = Path()
        ..moveTo(-beltSpan * 0.98, yOffset)
        ..quadraticBezierTo(0, yOffset + arcBow, beltSpan * 0.98, yOffset);

      final isUpperRim = i == 0;
      final isBottomBorder = i == streakOffsets.length - 1;
      final shift = (math.sin(flowPhase + i * 1.2) * 0.08).clamp(-0.08, 0.08);
      final baseAlpha = isUpperRim
          ? 0.96 * globalAlpha
          : (isBottomBorder ? 0.38 * globalAlpha : 0.64 * globalAlpha);

      final coreColor = isBottomBorder
          ? Color.lerp(_BlackHolePalette.violetMist, secondaryColor, 0.50)!
          : (isUpperRim
              ? _BlackHolePalette.whiteHot
              : accentColor);
      final midColor = isBottomBorder
          ? Color.lerp(_BlackHolePalette.rustHaze, secondaryColor, 0.42)!
          : _midPlasma;

      if (isUpperRim) {
        canvas.drawPath(
          ribbonPath,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5.5 + flattenT * 2.5
            ..strokeCap = StrokeCap.round
            ..shader = ui.Gradient.linear(
              Offset(-beltSpan, yOffset),
              Offset(beltSpan, yOffset),
              [
                Colors.transparent,
                _midPlasma.withValues(alpha: 0.52 * globalAlpha),
                accentColor.withValues(alpha: 0.90 * globalAlpha),
                _BlackHolePalette.whiteHot.withValues(alpha: 0.92 * globalAlpha),
                _midPlasma.withValues(alpha: 0.48 * globalAlpha),
                Colors.transparent,
              ],
              [
                0.0,
                0.20,
                (0.42 + shift).clamp(0.30, 0.54),
                (0.54 + shift).clamp(0.42, 0.66),
                0.80,
                1.0,
              ],
            )
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.0),
        );
      }

      canvas.drawPath(
        ribbonPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isUpperRim ? (1.7 + flattenT * 1.2) : 0.95
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(
            Offset(-beltSpan, yOffset),
            Offset(beltSpan, yOffset),
            [
              Colors.transparent,
              midColor.withValues(alpha: 0.40 * baseAlpha),
              coreColor.withValues(alpha: baseAlpha),
              midColor.withValues(alpha: 0.38 * baseAlpha),
              Colors.transparent,
            ],
            [
              0.0,
              0.24,
              (0.50 + shift).clamp(0.36, 0.64),
              0.78,
              1.0,
            ],
          ),
      );
    }

    // 5c. 刷新激活时沿前景吸积带飞掠的相对论流光斑
    if (isRefreshing && collapseProgress == 0) {
      final t = (spinPhase * 1.0) % 1.0;
      final bx = ui.lerpDouble(-wingSpan * 0.72, wingSpan * 0.72, t)!;
      final by = beltY - beltHalfH * 0.45;
      final spotAlpha = math.sin(t * math.pi).clamp(0.0, 1.0) * 0.78 * pullT;
      canvas.drawLine(
        Offset(bx - 18, by),
        Offset(bx + 18, by),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.0
          ..color = _BlackHolePalette.whiteHot.withValues(alpha: spotAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
      );
    }
  }

  /// 构建兼具真实圆球肩弧与凹弧捏合长翼尾的 Gargantua 透镜曲线（严格 G1 切线连续，无折角）。
  Path _buildPinchedArchPath({
    required double rx,
    required double ry,
    required double span,
    required bool upper,
    required double shoulderAngle,
  }) {
    final safeSpan = math.max(span, rx * 1.12);
    final signY = upper ? -1.0 : 1.0;
    final thetaL = upper ? (-math.pi + shoulderAngle) : (math.pi - shoulderAngle);
    final sweep = upper
        ? (math.pi - 2 * shoulderAngle)
        : -(math.pi - 2 * shoulderAngle);

    final cosS = math.cos(shoulderAngle);
    final sinS = math.sin(shoulderAngle);

    // 左侧入口点与切线延伸（保持单调柔滑过渡）
    final pL = Offset(-rx * cosS, signY * ry * sinS);
    const arm = 0.24;
    final cpL2 = Offset(pL.dx - arm * rx * sinS, pL.dy - signY * arm * ry * cosS);
    final cpL1 = Offset(
      math.min(cpL2.dx - 1.0, ui.lerpDouble(-safeSpan, cpL2.dx, 0.42)!),
      0,
    );

    // 右侧出口点与对称切线延伸
    final pR = Offset(rx * cosS, signY * ry * sinS);
    final cpR1 = Offset(pR.dx + arm * rx * sinS, pR.dy - signY * arm * ry * cosS);
    final cpR2 = Offset(
      math.max(cpR1.dx + 1.0, ui.lerpDouble(safeSpan, cpR1.dx, 0.42)!),
      0,
    );

    final domeRect = Rect.fromCenter(
      center: Offset.zero,
      width: rx * 2,
      height: ry * 2,
    );

    return Path()
      ..moveTo(-safeSpan, 0)
      ..cubicTo(cpL1.dx, cpL1.dy, cpL2.dx, cpL2.dy, pL.dx, pL.dy)
      ..arcTo(domeRect, thetaL, sweep, false)
      ..cubicTo(cpR1.dx, cpR1.dy, cpR2.dx, cpR2.dy, safeSpan, 0);
  }

  void _paintCollapseSingularity(
    Canvas canvas, {
    required double collapseProgress,
    required double strength,
  }) {
    final bloomIn = Curves.easeOutCubic.transform(
      ((collapseProgress - 0.20) / 0.28).clamp(0.0, 1.0),
    );
    final fadeOut = Curves.easeInOutCubic.transform(
      ((collapseProgress - 0.48) / 0.44).clamp(0.0, 1.0),
    );
    final dotOpacity = bloomIn * (1.0 - fadeOut) * strength;
    if (dotOpacity > 0.008) {
      final dotRadius = 3.2 * (0.45 + 0.55 * bloomIn) * (1.0 - fadeOut * 0.72);
      canvas.drawCircle(
        Offset.zero,
        dotRadius * 4.2,
        Paint()
          ..color = _midPlasma.withValues(
            alpha: 0.65 * dotOpacity,
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas.drawCircle(
        Offset.zero,
        dotRadius * 1.8,
        Paint()
          ..color = accentColor.withValues(alpha: 0.90 * dotOpacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8),
      );
      canvas.drawCircle(
        Offset.zero,
        dotRadius,
        Paint()..color = _BlackHolePalette.whiteHot.withValues(alpha: dotOpacity),
      );
    }

    final waveT = Curves.easeOutCubic.transform(
      ((collapseProgress - 0.34) / 0.56).clamp(0.0, 1.0),
    );
    if (waveT > 0.01 && waveT < 0.99) {
      final waveRadius = 4.0 + waveT * 30.0;
      final waveAlpha = math.sin(waveT * math.pi) * 0.68 * strength;
      if (waveAlpha > 0.008) {
        canvas.drawCircle(
          Offset.zero,
          waveRadius,
          Paint()
            ..color = accentColor.withValues(alpha: waveAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6 * (1.0 - waveT * 0.75)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant BlackHolePainter oldDelegate) =>
      oldDelegate.openProgress != openProgress ||
      oldDelegate.collapseProgress != collapseProgress ||
      oldDelegate.spinPhase != spinPhase ||
      oldDelegate.isRefreshing != isRefreshing ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.secondaryColor != secondaryColor;
}
