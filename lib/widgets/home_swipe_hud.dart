import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// 首屏触发「上滑心愿匹配」引导时，中间内容区向上微移的目标距离（单位：逻辑像素）。
const double kHomeSwipeHudLiftDistance = 36.0;

/// 计算首页首屏中间区域在引导期间的纵向微移偏移量（负值表示向上移动）。
///
/// 节奏设计（无弹跳，单次平滑上移 -> 停留 1 秒 -> 平滑回落）：
/// - `0.00 ~ 0.18`（约 0.33s）：平滑向上移动至 `-36px`；
/// - `0.18 ~ 0.74`（约 1.04s）：稳定停留在 `-36px` 位置，在底部留出清晰的提示空间；
/// - `0.74 ~ 1.00`（约 0.48s）：平滑回落至 `0.0px`。
double computeSwipeUpHudPageOffset(double progress) {
  final p = progress.clamp(0.0, 1.0);
  if (p <= 0.0 || p >= 1.0) return 0.0;

  if (p < 0.18) {
    final t = Curves.easeOutCubic.transform(p / 0.18);
    return -kHomeSwipeHudLiftDistance * t;
  }
  if (p <= 0.74) {
    return -kHomeSwipeHudLiftDistance;
  }
  final t = Curves.easeInOutCubic.transform((p - 0.74) / 0.26);
  return -kHomeSwipeHudLiftDistance * (1.0 - t);
}

/// 计算底部「上滑心愿匹配」HUD 的入场与退场透明度（`0.0 ~ 1.0`）。
double computeSwipeUpHudOpacity(double progress) {
  final p = progress.clamp(0.0, 1.0);
  if (p <= 0.10 || p >= 0.88) return 0.0;
  if (p < 0.22) {
    return Curves.easeOutCubic.transform((p - 0.10) / 0.12);
  }
  if (p <= 0.72) {
    return 1.0;
  }
  return (1.0 - Curves.easeInCubic.transform((p - 0.72) / 0.16)).clamp(
    0.0,
    1.0,
  );
}

/// 计算底部「上滑心愿匹配」HUD 的垂直滑入/收起偏移量（逻辑像素）。
double computeSwipeUpHudSlideY(double progress) {
  final p = progress.clamp(0.0, 1.0);
  if (p < 0.22) {
    final t = Curves.easeOutCubic.transform(((p - 0.10) / 0.12).clamp(0.0, 1.0));
    return 12.0 * (1.0 - t);
  }
  if (p <= 0.72) {
    return 0.0;
  }
  final t = Curves.easeInCubic.transform(((p - 0.72) / 0.16).clamp(0.0, 1.0));
  return 10.0 * t;
}

/// 首屏底部「上滑心愿匹配」扁平轻量引导 HUD（Apple HIG 纯平胶囊提示，无渐变、无扫光、无光晕）。
class HomeSwipeGestureHudOverlay extends StatelessWidget {
  const HomeSwipeGestureHudOverlay({
    super.key,
    required this.progress,
    this.onTap,
  });

  final double progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final opacity = computeSwipeUpHudOpacity(progress);
    if (opacity <= 0.005) return const SizedBox.shrink();

    final slideY = computeSwipeUpHudSlideY(progress);
    final holdPhase = ((progress - 0.20) / 0.56).clamp(0.0, 1.0);
    final arrowBreath = (math.sin(holdPhase * math.pi * 2.0) + 1.0) * 0.5;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 36,
      child: Opacity(
        opacity: opacity,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(
              bottom: 4,
              child: Transform.translate(
                offset: Offset(0, slideY),
                child: GestureDetector(
                  key: const Key('home-swipe-hud-pill'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: _WishMatchHudPill(arrowBreath: arrowBreath),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WishMatchHudPill extends StatelessWidget {
  const _WishMatchHudPill({required this.arrowBreath});

  final double arrowBreath;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: OriginColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CustomPaint(
              painter: _RisingChevronCuePainter(breath: arrowBreath),
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            '上滑心愿匹配',
            style: TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 12,
              height: 1.1,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 5),
          const Icon(
            Icons.auto_awesome_rounded,
            size: 13,
            color: OriginColors.accent,
          ),
        ],
      ),
    );
  }
}

/// 胶囊左侧的双层上指尖角箭头，随呼吸相位轻盈向上悬浮。
class _RisingChevronCuePainter extends CustomPainter {
  const _RisingChevronCuePainter({required this.breath});

  final double breath;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final lift = -breath * 1.6;
    const halfW = 4.2;
    const tipHeight = 3.2;

    for (var i = 0; i < 2; i++) {
      final baseTipY =
          (i == 0 ? 4.4 : 8.8) + lift + (i == 0 ? -breath * 0.4 : 0.0);
      final tailY = baseTipY + tipHeight;
      final path = Path()
        ..moveTo(cx - halfW, tailY)
        ..lineTo(cx, baseTipY)
        ..lineTo(cx + halfW, tailY);

      final color = i == 0
          ? OriginColors.accent
          : const Color(0xFF8E8E93).withValues(alpha: 0.55 + breath * 0.25);

      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = i == 0 ? 1.6 : 1.3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RisingChevronCuePainter oldDelegate) =>
      oldDelegate.breath != breath;
}

/// 仅在用户主动竖拖时显现的极简扁平边缘指示条（无渐变）。
class HomeEdgeDragPortalGlow extends StatelessWidget {
  const HomeEdgeDragPortalGlow({
    super.key,
    required this.onBottomEdge,
    required this.accentColor,
    required this.pullIntensity,
  });

  final bool onBottomEdge;
  final Color accentColor;
  final double pullIntensity;

  @override
  Widget build(BuildContext context) {
    final barWidth = 36.0 + pullIntensity * 28.0;
    return Positioned(
      left: 0,
      right: 0,
      bottom: onBottomEdge ? 6 : null,
      top: onBottomEdge ? null : 6,
      child: IgnorePointer(
        child: Center(
          child: Container(
            width: barWidth,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFF8E8E93).withValues(
                alpha: (0.28 + pullIntensity * 0.35).clamp(0.0, 0.7),
              ),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ),
    );
  }
}
