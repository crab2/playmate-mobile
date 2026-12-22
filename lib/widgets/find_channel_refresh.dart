import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import 'find_channel_refresh_painter.dart';

/// 找陪玩三大子频道的下拉刷新视觉语义标识。
enum FindRefreshChannel {
  /// 客服：薄荷青声波耳麦信标 + 雷达水波纹
  support,

  /// 服务：活力青柠 / 深橄榄绿起源战徽 + 高速切线扫描弧
  services,

  /// 陪玩：星云紫双星芒雷达 + 伴星轨道节点
  companions,
}

/// 下拉刷新容器的五阶段生命周期。
enum FindRefreshPhase { idle, pulling, refreshing, completing, collapsing }

/// 频道专属亮色刷新色板（与顶部频道切换条及 DESIGN.md 严格对齐）。
class FindRefreshPalette {
  const FindRefreshPalette({
    required this.accent,
    required this.secondary,
    required this.softWash,
    required this.badgeFill,
    required this.badgeInk,
    required this.badgeBorder,
    required this.sweepLead,
  });

  final Color accent;
  final Color secondary;
  final Color softWash;
  final Color badgeFill;
  final Color badgeInk;
  final Color badgeBorder;
  final Color sweepLead;

  /// 客服频道：薄荷青（对齐 TwitchDiscoveryColors.supportMint）
  static const support = FindRefreshPalette(
    accent: OriginColors.info,
    secondary: CompanionColors.accentLight,
    softWash: OriginColors.infoSoft,
    badgeFill: OriginColors.info,
    badgeInk: Colors.white,
    badgeBorder: OriginColors.info,
    sweepLead: OriginColors.info,
  );

  /// 服务频道：活力青柠实底配深炭字 + 深橄榄绿轨道描边
  static const services = FindRefreshPalette(
    accent: OriginColors.accent,
    secondary: OriginColors.signal,
    softWash: OriginColors.limeSoft,
    badgeFill: OriginColors.signal,
    badgeInk: OriginColors.ink,
    badgeBorder: OriginColors.limeBorder,
    sweepLead: OriginColors.accent,
  );

  /// 陪玩频道：星云紫 + 亮薰衣草伴星
  static const companions = FindRefreshPalette(
    accent: OriginColors.violet,
    secondary: Color(0xFFA78BFA),
    softWash: OriginColors.violetSoft,
    badgeFill: OriginColors.violet,
    badgeInk: Colors.white,
    badgeBorder: OriginColors.violet,
    sweepLead: OriginColors.violet,
  );

  static FindRefreshPalette forChannel(FindRefreshChannel channel) =>
      switch (channel) {
        FindRefreshChannel.support => support,
        FindRefreshChannel.services => services,
        FindRefreshChannel.companions => companions,
      };
}

/// 找陪玩模块专属「竞技战术准星 × 三频道战徽」下拉刷新容器（方案 A）：
/// - 非线性渐进橡皮筋阻尼（触发阈值默认 80 px，单手顺手省力）；
/// - 跨阈值瞬间触发 mediumImpact 触觉反馈、咔嗒锁色与扩展冲击环；
/// - 刷新态收拢至紧凑 84 px 稳态舞台，以纯矢量 120 fps 呈现频道专属扫描动效；
/// - 刷新成功时展示 220 ms 对勾亮闪确认脉冲，随后以零速余弦曲线无痕收拢。
class FindChannelPullToRefresh extends StatefulWidget {
  const FindChannelPullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.channel = FindRefreshChannel.support,
    this.triggerDistance = 80.0,
    this.refreshStageHeight = 84.0,
    this.maxStageHeight = 112.0,
    this.enabled = true,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final FindRefreshChannel channel;
  final double triggerDistance;
  final double refreshStageHeight;
  final double maxStageHeight;
  final bool enabled;

  FindRefreshPalette get palette => FindRefreshPalette.forChannel(channel);

  @override
  State<FindChannelPullToRefresh> createState() =>
      _FindChannelPullToRefreshState();
}

class _FindChannelPullToRefreshState extends State<FindChannelPullToRefresh>
    with TickerProviderStateMixin {
  late final AnimationController _spinController;
  late final AnimationController _settleController;
  late final AnimationController _armPulseController;
  late final AnimationController _completeController;
  late final AnimationController _collapseController;

  FindRefreshPhase _phase = FindRefreshPhase.idle;
  double _rawPull = 0.0;
  double _dampedHeight = 0.0;
  bool _userDragging = false;
  bool _armedHaptic = false;

  double _settleStartHeight = 0.0;
  double _settleStartProgress = 0.0;
  double _collapseStartHeight = 0.0;
  double _collapseStartProgress = 0.0;
  bool _collapseFromCompleted = false;
  double _spinAccum = 0.0;
  double _lastSpinTick = 0.0;
  int _refreshToken = 0;

  static const double _rubberStiffness = 1.18;

  double _dampedFromRaw(double raw) {
    if (raw <= 0) return 0.0;
    final maxH = widget.maxStageHeight;
    return maxH * (1.0 - math.exp(-raw / (maxH * _rubberStiffness)));
  }

  double _rawFromDamped(double height) {
    final maxH = widget.maxStageHeight;
    final clamped = height.clamp(0.0, maxH - 0.5);
    if (clamped <= 0) return 0.0;
    return -maxH * _rubberStiffness * math.log(1.0 - clamped / maxH);
  }

  double get _pullRatio =>
      (widget.triggerDistance <= 0
              ? 0.0
              : _dampedHeight / widget.triggerDistance)
          .clamp(0.0, 1.40);

  double get _currentHeight {
    switch (_phase) {
      case FindRefreshPhase.idle:
        return 0.0;
      case FindRefreshPhase.pulling:
        return _dampedHeight;
      case FindRefreshPhase.refreshing:
        if (_settleController.isAnimating) {
          final t = Curves.easeOutCubic.transform(_settleController.value);
          return ui.lerpDouble(
            _settleStartHeight,
            widget.refreshStageHeight,
            t,
          )!;
        }
        return widget.refreshStageHeight;
      case FindRefreshPhase.completing:
        return widget.refreshStageHeight;
      case FindRefreshPhase.collapsing:
        final t = _collapseController.value.clamp(0.0, 1.0);
        final eased = math.pow(t, 1.25).toDouble();
        final factor = 0.5 * (1.0 + math.cos(math.pi * eased));
        return _collapseStartHeight * factor;
    }
  }

  double get _currentOpenProgress {
    switch (_phase) {
      case FindRefreshPhase.idle:
        return 0.0;
      case FindRefreshPhase.pulling:
        return _pullRatio;
      case FindRefreshPhase.refreshing:
        if (_settleController.isAnimating) {
          final t = Curves.easeOutCubic.transform(_settleController.value);
          return ui.lerpDouble(_settleStartProgress, 1.0, t)!;
        }
        return 1.0;
      case FindRefreshPhase.completing:
        return 1.0;
      case FindRefreshPhase.collapsing:
        return _collapseStartProgress;
    }
  }

  @override
  void initState() {
    super.initState();
    _spinController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1350),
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
      duration: const Duration(milliseconds: 240),
    );
    _armPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _completeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _collapseController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 260),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() {
              _phase = FindRefreshPhase.idle;
              _rawPull = 0.0;
              _dampedHeight = 0.0;
              _collapseStartHeight = 0.0;
              _collapseStartProgress = 0.0;
              _collapseFromCompleted = false;
              _armedHaptic = false;
            });
          }
        });
  }

  @override
  void dispose() {
    _refreshToken++;
    _spinController.dispose();
    _settleController.dispose();
    _armPulseController.dispose();
    _completeController.dispose();
    _collapseController.dispose();
    super.dispose();
  }

  bool get _isLockedPhase =>
      _phase == FindRefreshPhase.refreshing ||
      _phase == FindRefreshPhase.completing;

  bool _handleScrollNotification(ScrollNotification notification) {
    if (!widget.enabled || notification.metrics.axis != Axis.vertical) {
      return false;
    }

    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null && !_isLockedPhase) {
        _userDragging = true;
      }
      return false;
    }

    if (notification is OverscrollNotification) {
      if (_isLockedPhase) return false;
      final isTopEdge =
          notification.metrics.pixels <=
          notification.metrics.minScrollExtent + 0.5;
      if (isTopEdge &&
          notification.overscroll < 0 &&
          (notification.dragDetails != null || _userDragging)) {
        _applyRawDelta(-notification.overscroll * 0.92);
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      if (_isLockedPhase) return false;
      final pixels = notification.metrics.pixels;
      if (pixels < notification.metrics.minScrollExtent &&
          (notification.dragDetails != null || _userDragging)) {
        final bounceRaw =
            (notification.metrics.minScrollExtent - pixels) * 1.35;
        _setRawPull(bounceRaw);
      } else if (_phase == FindRefreshPhase.pulling &&
          _dampedHeight > 0 &&
          notification.dragDetails != null &&
          (notification.scrollDelta ?? 0) > 0) {
        _applyRawDelta(-(notification.scrollDelta ?? 0) * 1.15);
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      _finishDrag();
    }
    return false;
  }

  void _applyRawDelta(double delta) {
    final baseRaw = _phase == FindRefreshPhase.collapsing
        ? _rawFromDamped(_currentHeight)
        : _rawPull;
    _setRawPull(baseRaw + delta);
  }

  void _setRawPull(double rawDistance) {
    final clampedRaw = math.max(0.0, rawDistance);
    final damped = _dampedFromRaw(clampedRaw);
    if (damped <= 0.5 && _phase == FindRefreshPhase.idle) return;

    if (_collapseController.isAnimating) {
      _collapseController.stop();
      _collapseFromCompleted = false;
    }

    final crossed = damped >= widget.triggerDistance;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (crossed && !_armedHaptic) {
      _armedHaptic = true;
      HapticFeedback.mediumImpact();
      if (!disableAnimations) {
        _armPulseController.forward(from: 0);
      }
    } else if (!crossed &&
        _armedHaptic &&
        damped < widget.triggerDistance * 0.86) {
      _armedHaptic = false;
    }

    setState(() {
      _rawPull = clampedRaw;
      _dampedHeight = damped;
      _phase = damped > 0.5 ? FindRefreshPhase.pulling : FindRefreshPhase.idle;
    });
  }

  void _finishDrag() {
    _userDragging = false;
    if (_phase != FindRefreshPhase.pulling) return;

    if (_dampedHeight >= widget.triggerDistance) {
      _beginRefresh();
    } else if (_dampedHeight > 0.5) {
      _beginCollapse(
        fromHeight: _currentHeight,
        fromProgress: _pullRatio,
        completed: false,
      );
    } else {
      setState(() {
        _phase = FindRefreshPhase.idle;
        _rawPull = 0.0;
        _dampedHeight = 0.0;
        _armedHaptic = false;
      });
    }
  }

  Future<void> _beginRefresh() async {
    final token = ++_refreshToken;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    HapticFeedback.lightImpact();

    _settleStartHeight = _currentHeight;
    _settleStartProgress = _pullRatio;

    setState(() {
      _phase = FindRefreshPhase.refreshing;
      _dampedHeight = widget.triggerDistance;
      _rawPull = _rawFromDamped(widget.triggerDistance);
    });

    if (!disableAnimations) {
      _lastSpinTick = _spinController.value;
      if (_spinController.value == 0.0) {
        _spinAccum += 0.01;
      }
      _spinController.repeat();
      _settleController.forward(from: 0);
    }

    var succeeded = true;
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
      // 刷新异常由调用方展示错误横幅；失败时不虚构完成对勾，直接平滑收起
      succeeded = false;
    }

    if (!mounted || token != _refreshToken) return;
    _settleController.stop();
    _spinController.stop();

    if (disableAnimations) {
      _resetToIdle();
      return;
    }

    if (succeeded) {
      HapticFeedback.selectionClick();
      setState(() {
        _phase = FindRefreshPhase.completing;
      });
      await _completeController.forward(from: 0);
      if (!mounted || token != _refreshToken) return;
    }

    _beginCollapse(
      fromHeight: _currentHeight,
      fromProgress: _currentOpenProgress,
      completed: succeeded,
    );
  }

  void _beginCollapse({
    required double fromHeight,
    required double fromProgress,
    required bool completed,
  }) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations || fromHeight <= 1.0) {
      _resetToIdle();
      return;
    }

    final ratio = fromProgress.clamp(0.15, 1.0);
    _collapseController.duration = Duration(
      milliseconds: (180 + 80 * ratio).round(),
    );
    setState(() {
      _phase = FindRefreshPhase.collapsing;
      _collapseStartHeight = fromHeight;
      _collapseStartProgress = fromProgress.clamp(0.05, 1.3);
      _collapseFromCompleted = completed;
    });
    _collapseController.forward(from: 0);
  }

  void _resetToIdle() {
    _settleController.stop();
    _spinController.stop();
    _armPulseController.stop();
    _completeController.stop();
    _collapseController.stop();
    setState(() {
      _phase = FindRefreshPhase.idle;
      _rawPull = 0.0;
      _dampedHeight = 0.0;
      _collapseStartHeight = 0.0;
      _collapseStartProgress = 0.0;
      _collapseFromCompleted = false;
      _armedHaptic = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Column(
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([
              _spinController,
              _settleController,
              _armPulseController,
              _completeController,
              _collapseController,
            ]),
            builder: (context, _) {
              final height = _currentHeight;
              if (height <= 0.5 && _phase == FindRefreshPhase.idle) {
                return const SizedBox.shrink();
              }
              final collapseProgress = _phase == FindRefreshPhase.collapsing
                  ? _collapseController.value
                  : 0.0;
              final completeProgress = _phase == FindRefreshPhase.completing
                  ? _completeController.value
                  : (_phase == FindRefreshPhase.collapsing &&
                            _collapseFromCompleted
                        ? 1.0
                        : 0.0);
              final armPulse = _armPulseController.isAnimating
                  ? _armPulseController.value
                  : 0.0;
              final openProgress = _currentOpenProgress;
              final isArmed =
                  _phase == FindRefreshPhase.refreshing ||
                  _phase == FindRefreshPhase.completing ||
                  (_phase == FindRefreshPhase.collapsing &&
                      _collapseFromCompleted) ||
                  openProgress >= 1.0;

              return ClipRect(
                child: SizedBox(
                  key: const Key('find-refresh-stage'),
                  height: height,
                  width: double.infinity,
                  child: CustomPaint(
                    key: const Key('find-refresh-canvas'),
                    painter: TacticalLockRefreshPainter(
                      channel: widget.channel,
                      palette: palette,
                      phase: _phase,
                      openProgress: openProgress,
                      armPulse: armPulse,
                      spinPhase: _spinAccum,
                      completeProgress: completeProgress,
                      collapseProgress: collapseProgress,
                      isArmed: isArmed,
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
