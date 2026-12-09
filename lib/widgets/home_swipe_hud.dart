import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'twitch_discovery_ui.dart';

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
///
/// 中间内容率先开始向上移动，底部空间打开后 HUD 顺势浮现并完整停留约 1 秒，
/// 最后在中间内容回落前先行柔和淡出，避免与底部卡片产生视觉碰撞。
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

/// 首屏底部「上滑心愿匹配」重新设计 HUD：
/// - 配合中间区域上移停留 1 秒的新交互，在底部打开的留白区以「下方心愿匹配传送门边缘光晕 + 悬浮玻璃胶囊」形态浮现；
/// - 内含流畅单次扫光、双向呼吸上指箭头、星辉微标与「上滑心愿匹配」清晰文案；
/// - 支持直接点击跳转或顺势上滑切换至「心愿匹配」次屏，播放结束后自动淡出消失。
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
    // 停留阶段内的柔和呼吸相位与单次轻扫光进度
    final holdPhase = ((progress - 0.20) / 0.56).clamp(0.0, 1.0);
    final arrowBreath = (math.sin(holdPhase * math.pi * 2.0) + 1.0) * 0.5;
    final shimmerPos = ((progress - 0.24) / 0.44).clamp(-0.2, 1.2);

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 46,
      child: Opacity(
        opacity: opacity,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            // 1. 底部边缘心愿匹配传送门光雾与修长地平线（不拦截拖拽/点击）
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _WishPortalHorizonPainter(glowPulse: arrowBreath),
                ),
              ),
            ),
            // 2. 浮现于底部留白区中央的「上滑心愿匹配」引导胶囊
            Positioned(
              bottom: 7,
              child: Transform.translate(
                offset: Offset(0, slideY),
                child: GestureDetector(
                  key: const Key('home-swipe-hud-pill'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: _WishMatchHudPill(
                    arrowBreath: arrowBreath,
                    shimmerPos: shimmerPos,
                  ),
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
  const _WishMatchHudPill({
    required this.arrowBreath,
    required this.shimmerPos,
  });

  final double arrowBreath;
  final double shimmerPos;

  @override
  Widget build(BuildContext context) {
    const violet = TwitchDiscoveryColors.companionViolet;
    const lime = OriginColors.signal;

    return Container(
      height: 30,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xEB171329),
            Color(0xF0121927),
            Color(0xEB151D26),
          ],
        ),
        border: Border.all(
          color: violet.withValues(alpha: 0.56),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: TwitchDiscoveryColors.violet.withValues(
              alpha: 0.24 + arrowBreath * 0.10,
            ),
            blurRadius: 16,
            spreadRadius: -2,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.36),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: CustomPaint(
          foregroundPainter: _PillSweepShimmerPainter(shimmerPos: shimmerPos),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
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
                const SizedBox(width: 7),
                const Text(
                  '上滑心愿匹配',
                  style: TextStyle(
                    color: Color(0xFFF4EEFF),
                    fontSize: 12,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 13,
                  color: Color.lerp(violet, lime, 0.35),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 胶囊内部轻量斜向扫光，增强「可上滑拉起次屏」的质感提示。
class _PillSweepShimmerPainter extends CustomPainter {
  const _PillSweepShimmerPainter({required this.shimmerPos});

  final double shimmerPos;

  @override
  void paint(Canvas canvas, Size size) {
    if (shimmerPos <= -0.19 || shimmerPos >= 1.19) return;
    final center = shimmerPos * size.width;
    final halfBand = size.width * 0.24;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(-1.0, -0.3),
          end: Alignment(1.0, 0.3),
          colors: [
            Colors.transparent,
            TwitchDiscoveryColors.companionViolet.withValues(alpha: 0.14),
            OriginColors.signal.withValues(alpha: 0.12),
            Colors.transparent,
          ],
          stops: const [0.0, 0.42, 0.58, 1.0],
        ).createShader(
          Rect.fromLTWH(center - halfBand, 0, halfBand * 2, size.height),
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _PillSweepShimmerPainter oldDelegate) =>
      oldDelegate.shimmerPos != shimmerPos;
}

/// 胶囊左侧的双层上指尖角箭头，随呼吸相位轻盈向上悬浮。
class _RisingChevronCuePainter extends CustomPainter {
  const _RisingChevronCuePainter({required this.breath});

  final double breath;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final lift = -breath * 1.8;
    const halfW = 4.2;
    const tipHeight = 3.2;

    for (var i = 0; i < 2; i++) {
      final baseTipY = (i == 0 ? 4.4 : 8.8) + lift + (i == 0 ? -breath * 0.5 : 0.0);
      final tailY = baseTipY + tipHeight;
      final path = Path()
        ..moveTo(cx - halfW, tailY)
        ..lineTo(cx, baseTipY)
        ..lineTo(cx + halfW, tailY);

      final color = i == 0
          ? OriginColors.signal.withValues(alpha: 0.85 + breath * 0.15)
          : TwitchDiscoveryColors.companionViolet.withValues(
              alpha: 0.52 + breath * 0.28,
            );

      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = i == 0 ? 1.65 : 1.3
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

/// 底部留白区光晕与微光地平线，营造下方「心愿匹配」舞台待拉起的通透纵深感。
class _WishPortalHorizonPainter extends CustomPainter {
  const _WishPortalHorizonPainter({required this.glowPulse});

  final double glowPulse;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h),
        width: w * 0.88,
        height: h * 1.9,
      ),
      Paint()
        ..shader = RadialGradient(
          center: Alignment.bottomCenter,
          radius: 1.0,
          colors: [
            TwitchDiscoveryColors.violet.withValues(
              alpha: 0.22 + glowPulse * 0.08,
            ),
            TwitchDiscoveryColors.companionViolet.withValues(alpha: 0.07),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Offset.zero & size),
    );
    canvas.restore();

    final lineY = h - 1.0;
    canvas.drawLine(
      Offset(w * 0.08, lineY),
      Offset(w * 0.92, lineY),
      Paint()
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.transparent,
            TwitchDiscoveryColors.companionViolet.withValues(alpha: 0.42),
            OriginColors.signal.withValues(alpha: 0.55),
            TwitchDiscoveryColors.companionViolet.withValues(alpha: 0.42),
            Colors.transparent,
          ],
          stops: const [0.0, 0.25, 0.50, 0.75, 1.0],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _WishPortalHorizonPainter oldDelegate) =>
      oldDelegate.glowPulse != glowPulse;
}

/// 仅在用户主动竖拖时显现的边缘能量光晕。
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
    final stripHeight = 10.0 + pullIntensity * 16.0;
    return Positioned(
      left: 0,
      right: 0,
      bottom: onBottomEdge ? 0 : null,
      top: onBottomEdge ? null : 0,
      height: stripHeight,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: onBottomEdge
                  ? Alignment.bottomCenter
                  : Alignment.topCenter,
              end: onBottomEdge ? Alignment.topCenter : Alignment.bottomCenter,
              colors: [
                accentColor.withValues(alpha: 0.32 * pullIntensity),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
