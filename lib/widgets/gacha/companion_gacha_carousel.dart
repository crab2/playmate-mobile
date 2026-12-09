import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models.dart';
import 'companion_gacha_cards.dart';
import 'companion_gacha_models.dart';

/// 心愿匹配 3D 环形焦点人像轮播舞台：
/// - 支持跟手左右滑动与速度惯性切卡；
/// - 3 张卡片沿 3D 环形轨道无缝循环滑动，无边界跳变；
/// - 具备景深缩放、透视偏转与弧线起伏动效，卡片本身保持干净无光影/扫光特效。
class CompanionGachaSpotlightCarousel extends StatefulWidget {
  const CompanionGachaSpotlightCarousel({
    super.key,
    required this.companions,
    required this.slotCount,
    required this.prompt,
    required this.drawAnimation,
    required this.isRevealed,
    required this.resetToken,
    required this.disableAnimations,
    required this.onSelectCompanion,
    required this.onTapMystery,
    this.onOrbitChanged,
  });

  final List<Companion> companions;
  final int slotCount;
  final CompanionGachaPrompt prompt;
  final Animation<double> drawAnimation;
  final bool isRevealed;
  final int resetToken;
  final bool disableAnimations;
  final ValueChanged<Companion> onSelectCompanion;
  final VoidCallback onTapMystery;
  final ValueChanged<double>? onOrbitChanged;

  @override
  State<CompanionGachaSpotlightCarousel> createState() =>
      _CompanionGachaSpotlightCarouselState();
}

class _CompanionGachaSpotlightCarouselState
    extends State<CompanionGachaSpotlightCarousel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _settleController;

  double _position = 1.0;
  double _settleFrom = 1.0;
  double _settleTo = 1.0;
  bool _isDragging = false;
  double _dragStartPosition = 1.0;
  int _lastDetentSlot = 1;

  int get _defaultFocusedIndex => widget.slotCount >= 2 ? 1 : 0;

  @override
  void initState() {
    super.initState();
    _position = _defaultFocusedIndex.toDouble();
    _settleFrom = _position;
    _settleTo = _position;
    _lastDetentSlot = _defaultFocusedIndex;

    _settleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..addListener(_handleSettleTick);
  }

  @override
  void didUpdateWidget(covariant CompanionGachaSpotlightCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final slotChanged = oldWidget.slotCount != widget.slotCount;
    final resetChanged = oldWidget.resetToken != widget.resetToken;
    if (slotChanged || resetChanged) {
      _settleController.stop();
      _isDragging = false;
      final target = _defaultFocusedIndex.toDouble();
      _position = target;
      _settleFrom = target;
      _settleTo = target;
      _lastDetentSlot = _defaultFocusedIndex;
    }
  }

  @override
  void dispose() {
    _settleController.dispose();
    super.dispose();
  }

  int _normalizeSlot(double position, int count) {
    if (count <= 0) return 0;
    final rounded = position.round();
    return ((rounded % count) + count) % count;
  }

  double _wrappedDelta(int slotIndex, double position, int count) {
    if (count <= 1) return 0.0;
    var raw = (slotIndex - position) % count;
    if (raw > count / 2.0) {
      raw -= count;
    }
    return raw;
  }

  void _handleSettleTick() {
    const curve = Cubic(0.18, 0.96, 0.28, 1.0);
    final t = curve.transform(_settleController.value);
    final nextPos = _settleFrom + (_settleTo - _settleFrom) * t;
    final nextSlot = _normalizeSlot(nextPos, widget.slotCount);

    setState(() {
      _position = nextPos;
      _lastDetentSlot = nextSlot;
    });
    _emitOrbit();
  }

  void _emitOrbit() {
    final cb = widget.onOrbitChanged;
    if (cb == null) return;
    cb(math.sin((_position - _defaultFocusedIndex) * 1.25));
  }

  void _animateToPosition(
    double targetPosition, {
    double velocityPixelsPerSecond = 0.0,
  }) {
    if (widget.disableAnimations) {
      _settleController.stop();
      setState(() {
        _position = targetPosition;
        _settleFrom = targetPosition;
        _settleTo = targetPosition;
        _lastDetentSlot = _normalizeSlot(targetPosition, widget.slotCount);
      });
      _emitOrbit();
      return;
    }

    final distance = (targetPosition - _position).abs();
    if (distance < 0.001) {
      setState(() {
        _position = targetPosition;
        _lastDetentSlot = _normalizeSlot(targetPosition, widget.slotCount);
      });
      _emitOrbit();
      return;
    }

    final speedFactor = (velocityPixelsPerSecond.abs() / 1600.0).clamp(
      0.0,
      1.0,
    );
    final baseMs = (280 + distance * 90 - speedFactor * 70).round().clamp(
      230,
      400,
    );

    _settleFrom = _position;
    _settleTo = targetPosition;
    _settleController.duration = Duration(milliseconds: baseMs);
    _settleController.forward(from: 0);
  }

  void _animateToSlot(int targetSlot) {
    final count = widget.slotCount;
    if (count <= 1) return;
    final delta = _wrappedDelta(targetSlot, _position, count);
    if (delta.abs() < 0.001) return;
    HapticFeedback.selectionClick();
    _animateToPosition(_position + delta);
  }

  void _handleDragStart(DragStartDetails details) {
    if (widget.slotCount <= 1) return;
    _settleController.stop();
    _isDragging = true;
    _dragStartPosition = _position;
  }

  void _handleDragUpdate(DragUpdateDetails details, double stepWidth) {
    if (!_isDragging || widget.slotCount <= 1) return;
    final effectiveStep = math.max(120.0, stepWidth);
    final nextPos = _position - (details.delta.dx / effectiveStep);
    final nextSlot = _normalizeSlot(nextPos, widget.slotCount);
    if (nextSlot != _lastDetentSlot) {
      HapticFeedback.selectionClick();
      _lastDetentSlot = nextSlot;
    }

    setState(() {
      _position = nextPos;
    });
    _emitOrbit();
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_isDragging || widget.slotCount <= 1) return;
    _isDragging = false;
    final velocity = details.primaryVelocity ?? 0.0;
    final startSnap = _dragStartPosition.round();
    final moved = _position - startSnap;

    final int targetSnap;
    if (velocity < -240) {
      targetSnap = _position.floor() + 1;
    } else if (velocity > 240) {
      targetSnap = _position.ceil() - 1;
    } else if (moved > 0.22) {
      targetSnap = math.max(startSnap + 1, _position.round());
    } else if (moved < -0.22) {
      targetSnap = math.min(startSnap - 1, _position.round());
    } else {
      targetSnap = startSnap;
    }

    final targetSlot = _normalizeSlot(targetSnap.toDouble(), widget.slotCount);
    if (targetSlot != _lastDetentSlot) {
      HapticFeedback.selectionClick();
      _lastDetentSlot = targetSlot;
    }

    _animateToPosition(
      targetSnap.toDouble(),
      velocityPixelsPerSecond: velocity,
    );
  }

  void _handleDragCancel() {
    if (!_isDragging) return;
    _isDragging = false;
    _animateToPosition(_position.round().toDouble());
  }

  void _handleTapCardSlot(int slotIndex) {
    if (_isDragging) return;
    if (slotIndex < 0 || slotIndex >= widget.companions.length) return;
    final focusedSlot = _normalizeSlot(_position, widget.slotCount);
    if (slotIndex == focusedSlot &&
        (_position - _position.round()).abs() < 0.12) {
      widget.onSelectCompanion(widget.companions[slotIndex]);
      return;
    }
    _animateToSlot(slotIndex);
  }

  _CardOrbitPose _computePose({
    required double raw,
    required int slotCount,
    required double sideOffset,
    required double sideScale,
  }) {
    if (slotCount <= 1) {
      return const _CardOrbitPose(
        dx: 0,
        dy: 0,
        scale: 1,
        opacity: 1,
        rotateY: 0,
        rotateZ: 0,
        depth: 1,
        frontness: 1,
        backness: 0,
      );
    }

    if (slotCount == 2) {
      final angle = raw * math.pi;
      final depth = math.cos(angle);
      final frontness = ((depth + 1.0) * 0.5).clamp(0.0, 1.0);
      final sinA = math.sin(angle);
      final dx = sideOffset * (0.45 * (1.0 - depth) + 0.75 * sinA);
      final dy = (1.0 - frontness) * 6.0;
      final scale =
          sideScale + (1.0 - sideScale) * Curves.easeOut.transform(frontness);
      final opacity = 0.74 + 0.26 * frontness;
      return _CardOrbitPose(
        dx: dx,
        dy: dy,
        scale: scale,
        opacity: opacity,
        rotateY: -0.18 * sinA,
        rotateZ: 0.024 * sinA,
        depth: depth,
        frontness: frontness,
        backness: 0.0,
      );
    }

    final stepAngle = (2 * math.pi) / slotCount;
    final theta = raw * stepAngle;
    final sinT = math.sin(theta);
    final depth = math.cos(theta);
    final sideDepth = math.cos(stepAngle);
    final orbitRadiusX = sideOffset / math.sin(stepAngle);
    final dx = sinT * orbitRadiusX;

    final frontness = ((depth - sideDepth) / (1.0 - sideDepth)).clamp(0.0, 1.0);
    final backness = sideDepth > -0.999
        ? ((sideDepth - depth) / (sideDepth + 1.0)).clamp(0.0, 1.0)
        : 0.0;

    final scale =
        (sideScale +
                (1.0 - sideScale) * Curves.easeOut.transform(frontness) -
                0.16 * backness)
            .clamp(0.56, 1.0);
    final opacity =
        ((0.74 + 0.26 * frontness) *
                (1.0 - 0.82 * Curves.easeIn.transform(backness)))
            .clamp(0.08, 1.0);
    final dy = (1.0 - frontness) * 6.0 + backness * 8.0;

    return _CardOrbitPose(
      dx: dx,
      dy: dy,
      scale: scale,
      opacity: opacity,
      rotateY: -0.22 * sinT,
      rotateZ: 0.028 * sinT,
      depth: depth,
      frontness: frontness,
      backness: backness,
    );
  }

  @override
  Widget build(BuildContext context) {
    final slotCount = widget.slotCount;
    final focusedSlot = _normalizeSlot(_position, slotCount);

    return LayoutBuilder(
      builder: (context, constraints) {
        final indicatorSpace = slotCount > 1 ? 26.0 : 0.0;
        final availableHeight = math.max(
          150.0,
          constraints.maxHeight - indicatorSpace,
        );
        final stageWidth = constraints.maxWidth;

        final centerWidth = (stageWidth * 0.575).clamp(168.0, 240.0);
        final rawHeight = (availableHeight - 14).clamp(150.0, 368.0);
        final centerHeight = math.min(rawHeight, centerWidth * 1.48);

        const sideScale = 0.82;
        final sideGap = stageWidth < 360 ? 12.0 : 14.0;
        final sideOffset = centerWidth * (0.5 + sideScale * 0.5) + sideGap;

        final poses = <int, _CardOrbitPose>{};
        for (var i = 0; i < slotCount; i++) {
          final raw = _wrappedDelta(i, _position, slotCount);
          poses[i] = _computePose(
            raw: raw,
            slotCount: slotCount,
            sideOffset: sideOffset,
            sideScale: sideScale,
          );
        }

        // 按 3D 景深从远到近绘制，确保前景焦点卡自然置顶并优先响应点击
        final renderOrder = List<int>.generate(slotCount, (i) => i)
          ..sort((a, b) => poses[a]!.depth.compareTo(poses[b]!.depth));

        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GestureDetector(
              key: const Key('gacha-card-carousel-gesture'),
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: slotCount > 1 ? _handleDragStart : null,
              onHorizontalDragUpdate: slotCount > 1
                  ? (details) => _handleDragUpdate(details, sideOffset)
                  : null,
              onHorizontalDragEnd: slotCount > 1 ? _handleDragEnd : null,
              onHorizontalDragCancel: slotCount > 1 ? _handleDragCancel : null,
              child: SizedBox(
                height: centerHeight + 14,
                width: stageWidth,
                child: AnimatedBuilder(
                  animation: widget.drawAnimation,
                  builder: (context, _) {
                    return Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.hardEdge,
                      children: [
                        for (final slotIndex in renderOrder)
                          Builder(
                            builder: (context) {
                              final pose = poses[slotIndex]!;
                              final isFocused = slotIndex == focusedSlot;
                              final leftPos =
                                  (stageWidth - centerWidth) / 2 + pose.dx;

                              final orbitMatrix = Matrix4.identity()
                                ..setEntry(3, 2, 0.0014)
                                ..rotateY(pose.rotateY)
                                ..rotateZ(pose.rotateZ);

                              return Positioned(
                                key: ValueKey('gacha-spotlight-pos-$slotIndex'),
                                left: leftPos,
                                top: pose.dy,
                                width: centerWidth,
                                height: centerHeight,
                                child: IgnorePointer(
                                  ignoring: pose.backness > 0.35,
                                  child: Transform(
                                    alignment: Alignment.center,
                                    transform: orbitMatrix,
                                    child: Transform.scale(
                                      scale: pose.scale,
                                      child: Opacity(
                                        opacity: pose.opacity,
                                        child: AnimatedGachaCardSlot(
                                          slotIndex: slotIndex,
                                          companion:
                                              widget.isRevealed &&
                                                  slotIndex <
                                                      widget.companions.length
                                              ? widget.companions[slotIndex]
                                              : null,
                                          prompt: widget.prompt,
                                          drawProgress:
                                              widget.drawAnimation.value,
                                          isRevealed: widget.isRevealed,
                                          isFocused: isFocused,
                                          focusProgress: pose.frontness,
                                          cardHeight: centerHeight,
                                          onTapMystery: widget.onTapMystery,
                                          onTapCard: () =>
                                              _handleTapCardSlot(slotIndex),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            if (slotCount > 1) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < slotCount; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    GestureDetector(
                      key: Key('gacha-stage-dot-$i'),
                      onTap: () => _animateToSlot(i),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 4,
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          width: i == focusedSlot ? 18 : 5,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: i == focusedSlot
                                ? Colors.white.withValues(alpha: 0.92)
                                : Colors.white.withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _CardOrbitPose {
  const _CardOrbitPose({
    required this.dx,
    required this.dy,
    required this.scale,
    required this.opacity,
    required this.rotateY,
    required this.rotateZ,
    required this.depth,
    required this.frontness,
    required this.backness,
  });

  final double dx;
  final double dy;
  final double scale;
  final double opacity;
  final double rotateY;
  final double rotateZ;
  final double depth;
  final double frontness;
  final double backness;
}
