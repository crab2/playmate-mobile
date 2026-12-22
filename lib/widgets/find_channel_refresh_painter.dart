import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'find_channel_refresh.dart';

/// 方案 A「竞技战术准星 × 三频道专属战徽」纯矢量绘制器（无 MaskFilter.blur，120 fps）：
/// 1. 通透亮色径向氛围微晕，无硬边无暗色残影；
/// 2. 24 格精工刻度轨 + 渐进进度弧 / 双切线高速扫描弧；
/// 3. 四角内抱机械准星卡榫，随下拉向心咬合并在跨阈值瞬间弹性过冲锁色；
/// 4. 白瓷浮雕圆徽跨阈值切换为高对比频道实底徽章；
/// 5. 三频道专属战徽与微动效：客服（耳麦声波 + 雷达圈）、服务（起源菱核）、陪玩（星芒 + 双卫星珠）；
/// 6. 刷新完成态绘制锐利对勾与扩散脉冲环后丝滑归零。
class TacticalLockRefreshPainter extends CustomPainter {
  const TacticalLockRefreshPainter({
    required this.channel,
    required this.palette,
    required this.phase,
    required this.openProgress,
    required this.armPulse,
    required this.spinPhase,
    required this.completeProgress,
    required this.collapseProgress,
    required this.isArmed,
  });

  final FindRefreshChannel channel;
  final FindRefreshPalette palette;
  final FindRefreshPhase phase;
  final double openProgress;
  final double armPulse;
  final double spinPhase;
  final double completeProgress;
  final double collapseProgress;
  final bool isArmed;

  bool get isRefreshing => phase == FindRefreshPhase.refreshing;
  bool get isCompleting => phase == FindRefreshPhase.completing;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    final center = Offset(cx, cy);

    final pullT = Curves.easeOutCubic.transform(openProgress.clamp(0.0, 1.0));
    final heightAlpha = (size.height / 36.0).clamp(0.0, 1.0);
    final collapseFade = (1.0 - collapseProgress.clamp(0.0, 1.0)).clamp(
      0.0,
      1.0,
    );
    final emergeAlpha = heightAlpha * collapseFade;
    if (emergeAlpha <= 0.008) return;

    // 1. 极淡亮色径向氛围微晕（平滑溶入 #F6F8FB 画布，无矩形边界）
    _paintDaylightWash(canvas, size, center, emergeAlpha);

    // 随容器高度自然缩放，避免低高度下拉起始帧出现上下边缘裁切
    final heightScale = (size.height / 76.0).clamp(0.58, 1.0);
    final armBounce = armPulse > 0.0
        ? math.sin(armPulse * math.pi) * 0.09
        : 0.0;
    final doneBounce = isCompleting
        ? math.sin(completeProgress * math.pi) * 0.06
        : 0.0;
    final badgeScale =
        ((0.72 + 0.28 * pullT) * heightScale + armBounce + doneBounce).clamp(
          0.50,
          1.14,
        );

    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(badgeScale, badgeScale);

    // 2. 阈值锁定冲击环 / 完成确认环 / 客服专属雷达声波环
    _paintRipples(canvas, emergeAlpha);

    // 3. 24 格精工刻度轨
    const trackR = 26.0;
    _paintPrecisionTicks(canvas, trackR, pullT, emergeAlpha);

    // 4. 拉出进度弧 / 刷新双切线高速扫描弧（含陪玩双卫星节点）
    _paintOrbitArcs(canvas, trackR, pullT, emergeAlpha);

    // 5. 四角内抱机械准星卡榫（拉出向心收拢，跨阈值咔嗒锁定）
    _paintTacticalBrackets(canvas, pullT, emergeAlpha);

    // 6. 中央白瓷浮雕圆徽（跨阈值翻转高对比实底频道徽章）
    _paintCenterBadge(canvas, emergeAlpha);

    canvas.restore();
  }

  void _paintDaylightWash(
    Canvas canvas,
    Size size,
    Offset center,
    double alpha,
  ) {
    final radius = math.max(size.width * 0.42, 118.0);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final peakAlpha = (isArmed ? 0.11 : 0.065) * alpha;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius,
          [
            palette.accent.withValues(alpha: peakAlpha),
            palette.secondary.withValues(alpha: peakAlpha * 0.36),
            Colors.transparent,
          ],
          const [0.0, 0.52, 1.0],
        ),
    );
    // 保留微弱中心提亮，衬托白瓷徽章层次
    canvas.drawOval(
      Rect.fromCenter(center: center, width: 112, height: 64),
      Paint()
        ..shader = RadialGradient(
          colors: [
            palette.softWash.withValues(alpha: 0.42 * alpha),
            Colors.transparent,
          ],
        ).createShader(rect),
    );
  }

  void _paintRipples(Canvas canvas, double alpha) {
    // 跨阈值瞬间爆发一圈清脆锁定微环
    if (armPulse > 0.005 && armPulse < 0.995) {
      final p = Curves.easeOutCubic.transform(armPulse);
      final ringAlpha = (1.0 - p) * 0.52 * alpha;
      canvas.drawCircle(
        Offset.zero,
        22.0 + p * 24.0,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * (1.0 - p * 0.55)
          ..color = palette.accent.withValues(alpha: ringAlpha),
      );
    }

    // 刷新完成脉冲确认环
    if (isCompleting && completeProgress > 0.01) {
      final p = Curves.easeOutCubic.transform(completeProgress);
      final ringAlpha = math.sin(p * math.pi) * 0.50 * alpha;
      if (ringAlpha > 0.005) {
        canvas.drawCircle(
          Offset.zero,
          21.0 + p * 25.0,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.9 * (1.0 - p * 0.5)
            ..color = palette.accent.withValues(alpha: ringAlpha),
        );
      }
    }

    // 客服频道专属：刷新期间发射两道同心薄荷雷达声波环
    if (isRefreshing && channel == FindRefreshChannel.support) {
      for (var i = 0; i < 2; i++) {
        final wave = (spinPhase * 0.92 + i * 0.5) % 1.0;
        final waveAlpha = (1.0 - wave) * 0.34 * alpha;
        canvas.drawCircle(
          Offset.zero,
          22.0 + wave * 20.0,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.35 * (1.0 - wave * 0.35)
            ..color = palette.secondary.withValues(alpha: waveAlpha),
        );
      }
    }
  }

  void _paintPrecisionTicks(
    Canvas canvas,
    double trackR,
    double pullT,
    double alpha,
  ) {
    const tickCount = 24;
    final tickPaint = Paint()..strokeCap = StrokeCap.round;

    for (var i = 0; i < tickCount; i++) {
      final frac = i / tickCount;
      final angle = -math.pi * 0.5 + frac * math.pi * 2.0;
      final isCardinal = i % 6 == 0;
      final lit = isRefreshing || completeProgress > 0.0 || frac <= pullT;

      tickPaint
        ..color = (lit ? palette.accent : const Color(0xFFCBD5E1)).withValues(
          alpha: (lit ? 0.46 : 0.55) * alpha,
        )
        ..strokeWidth = isCardinal ? 1.75 : 1.05;

      final cosA = math.cos(angle);
      final sinA = math.sin(angle);
      final inner = trackR - 1.5;
      final outer = trackR + (isCardinal ? 2.7 : 1.1);
      canvas.drawLine(
        Offset(cosA * inner, sinA * inner),
        Offset(cosA * outer, sinA * outer),
        tickPaint,
      );
    }
  }

  void _paintOrbitArcs(
    Canvas canvas,
    double trackR,
    double pullT,
    double alpha,
  ) {
    final trackRect = Rect.fromCircle(center: Offset.zero, radius: trackR);

    if (isRefreshing) {
      final start = -math.pi * 0.75 + spinPhase * math.pi * 2.0;
      const primarySweep = math.pi * 0.88;
      canvas.drawArc(
        trackRect,
        start,
        primarySweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.65
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            startAngle: 0,
            endAngle: primarySweep,
            transform: GradientRotation(start),
            colors: [
              palette.accent.withValues(alpha: 0.14 * alpha),
              palette.accent.withValues(alpha: 0.96 * alpha),
            ],
          ).createShader(trackRect),
      );

      // 对侧亮色副弧，增强高速切线张力
      final subStart = start + math.pi;
      const subSweep = math.pi * 0.46;
      canvas.drawArc(
        trackRect,
        subStart,
        subSweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.25
          ..strokeCap = StrokeCap.round
          ..color = palette.secondary.withValues(alpha: 0.92 * alpha),
      );

      // 主弧前导能量节点
      final leadAngle = start + primarySweep;
      canvas.drawCircle(
        Offset(math.cos(leadAngle) * trackR, math.sin(leadAngle) * trackR),
        3.0,
        Paint()..color = palette.sweepLead.withValues(alpha: alpha),
      );

      // 陪玩频道专属：副弧末端增加亮紫伴星节点，呼应「双星雷达」
      if (channel == FindRefreshChannel.companions) {
        final pairAngle = subStart + subSweep;
        canvas.drawCircle(
          Offset(math.cos(pairAngle) * trackR, math.sin(pairAngle) * trackR),
          2.5,
          Paint()..color = palette.secondary.withValues(alpha: alpha),
        );
      }
      return;
    }

    // 拉出蓄能与完成态进度弧
    final sweep = completeProgress > 0.0
        ? math.pi * 2.0
        : math.pi * 2.0 * pullT;
    if (sweep <= 0.02) return;
    canvas.drawArc(
      trackRect,
      -math.pi * 0.5,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = palette.accent.withValues(alpha: 0.92 * alpha),
    );
  }

  void _paintTacticalBrackets(Canvas canvas, double pullT, double alpha) {
    final lockDip = armPulse > 0.0 ? math.sin(armPulse * math.pi) * 2.0 : 0.0;
    final bDist = 31.5 + (1.0 - pullT) * 7.8 - lockDip;
    final rotation = isRefreshing
        ? spinPhase * math.pi * 0.25
        : (1.0 - pullT) * 0.26;
    final bracketColor = (isArmed ? palette.accent : const Color(0xFF94A3B8))
        .withValues(alpha: (isArmed ? 0.96 : 0.85) * alpha);

    final bracketPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.95
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = bracketColor;

    canvas.save();
    canvas.rotate(rotation);
    for (var q = 0; q < 4; q++) {
      canvas.save();
      canvas.rotate(q * math.pi * 0.5 + math.pi * 0.25);
      final path = Path()
        ..moveTo(bDist - 4.4, -5.0)
        ..lineTo(bDist, 0)
        ..lineTo(bDist - 4.4, 5.0);
      canvas.drawPath(path, bracketPaint);
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintCenterBadge(Canvas canvas, double alpha) {
    const badgeR = 19.0;

    // 轻量级无模糊双层柔和冷灰投影（保证 120 fps 流畅度）
    canvas.drawCircle(
      const Offset(0, 3.0),
      badgeR + 2.2,
      Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.045 * alpha),
    );
    canvas.drawCircle(
      const Offset(0, 1.8),
      badgeR + 0.6,
      Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.075 * alpha),
    );

    final fillColor = isArmed ? palette.badgeFill : Colors.white;
    final borderColor = isArmed
        ? palette.badgeBorder
        : const Color(0xFFDDE5EF);

    canvas.drawCircle(
      Offset.zero,
      badgeR,
      Paint()..color = fillColor.withValues(alpha: alpha),
    );
    canvas.drawCircle(
      Offset.zero,
      badgeR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..color = borderColor.withValues(alpha: alpha),
    );

    final glyphColor = (isArmed ? palette.badgeInk : palette.accent).withValues(
      alpha: alpha,
    );

    if (completeProgress > 0.0) {
      _paintAnimatedCheckmark(canvas, 13.0, completeProgress, glyphColor);
    } else {
      _paintChannelGlyph(canvas, 12.6, glyphColor);
    }
  }

  void _paintChannelGlyph(Canvas canvas, double r, Color color) {
    switch (channel) {
      case FindRefreshChannel.support:
        _paintSupportHeadsetGlyph(canvas, r, color);
      case FindRefreshChannel.services:
        _paintOriginServiceGlyph(canvas, r, color);
      case FindRefreshChannel.companions:
        _paintCompanionStarGlyph(canvas, r, color);
    }
  }

  /// 客服专属：精炼耳麦外弧 + 三柱动态声波
  void _paintSupportHeadsetGlyph(Canvas canvas, double r, Color color) {
    final archPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.95
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(0, 0.8), radius: r * 0.72),
      math.pi * 1.08,
      math.pi * 0.84,
      false,
      archPaint,
    );

    // 左右耳罩短柱
    final cupPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.45
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawLine(
      Offset(-r * 0.70, 0.8),
      Offset(-r * 0.70, r * 0.44),
      cupPaint,
    );
    canvas.drawLine(
      Offset(r * 0.70, 0.8),
      Offset(r * 0.70, r * 0.44),
      cupPaint,
    );

    // 三柱动态声波（刷新态平滑律动）
    final wavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.15
      ..strokeCap = StrokeCap.round
      ..color = color;
    const baseBars = [0.60, 1.0, 0.74];
    for (var i = -1; i <= 1; i++) {
      final level = isRefreshing
          ? 0.42 +
                0.58 *
                    math.sin(spinPhase * math.pi * 4.0 + i * 1.15).abs()
          : baseBars[i + 1];
      final h = r * 0.48 * level;
      final x = i * r * 0.30;
      canvas.drawLine(
        Offset(x, -h * 0.40 + 2.0),
        Offset(x, h * 0.74 + 2.0),
        wavePaint,
      );
    }
  }

  /// 服务专属：起源电竞八角 C 形能量环 + 右上切点 + 中心菱形核（呼应 OriginBrandMark）
  void _paintOriginServiceGlyph(Canvas canvas, double r, Color color) {
    final ringR = r * 0.66;
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: ringR),
      0.32,
      math.pi * 1.66,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3
        ..strokeCap = StrokeCap.round
        ..color = color,
    );

    // 右上速度能量切点
    final sx = math.cos(-0.56) * ringR;
    final sy = math.sin(-0.56) * ringR;
    _drawDiamond(canvas, Offset(sx, sy), r * 0.19, color);

    // 中心呼吸菱形核
    final pulse = isRefreshing
        ? 1.0 + 0.12 * math.sin(spinPhase * math.pi * 4.0)
        : 1.0;
    _drawDiamond(canvas, Offset.zero, r * 0.30 * pulse, color);
  }

  /// 陪玩专属：闪耀四角星芒 + 伴星微点
  void _paintCompanionStarGlyph(Canvas canvas, double r, Color color) {
    final rot = isRefreshing
        ? math.sin(spinPhase * math.pi * 2.0) * 0.22
        : 0.0;
    canvas.save();
    canvas.rotate(rot);
    _drawFourPointStar(canvas, Offset(-r * 0.06, r * 0.06), r * 0.62, color);

    final orbitAngle = isRefreshing
        ? -0.75 + spinPhase * math.pi * 2.0
        : -0.75;
    final pairDist = r * 0.68;
    canvas.drawCircle(
      Offset(math.cos(orbitAngle) * pairDist, math.sin(orbitAngle) * pairDist),
      r * 0.19,
      Paint()..color = color,
    );
    canvas.restore();
  }

  void _paintAnimatedCheckmark(
    Canvas canvas,
    double r,
    double progress,
    Color color,
  ) {
    final t = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    if (t <= 0.01) return;

    final p1 = Offset(-r * 0.44, r * 0.04);
    final p2 = Offset(-r * 0.10, r * 0.38);
    final p3 = Offset(r * 0.50, -r * 0.34);

    final path = Path()..moveTo(p1.dx, p1.dy);
    if (t < 0.42) {
      final seg = t / 0.42;
      path.lineTo(
        ui.lerpDouble(p1.dx, p2.dx, seg)!,
        ui.lerpDouble(p1.dy, p2.dy, seg)!,
      );
    } else {
      final seg = ((t - 0.42) / 0.58).clamp(0.0, 1.0);
      path
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(
          ui.lerpDouble(p2.dx, p3.dx, seg)!,
          ui.lerpDouble(p2.dy, p3.dy, seg)!,
        );
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.75
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  void _drawDiamond(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + radius, center.dy)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - radius, center.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawFourPointStar(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final cx = center.dx;
    final cy = center.dy;
    final path = Path()
      ..moveTo(cx, cy - radius)
      ..quadraticBezierTo(cx, cy, cx + radius, cy)
      ..quadraticBezierTo(cx, cy, cx, cy + radius)
      ..quadraticBezierTo(cx, cy, cx - radius, cy)
      ..quadraticBezierTo(cx, cy, cx, cy - radius)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant TacticalLockRefreshPainter oldDelegate) =>
      oldDelegate.channel != channel ||
      oldDelegate.palette != palette ||
      oldDelegate.phase != phase ||
      oldDelegate.openProgress != openProgress ||
      oldDelegate.armPulse != armPulse ||
      oldDelegate.spinPhase != spinPhase ||
      oldDelegate.completeProgress != completeProgress ||
      oldDelegate.collapseProgress != collapseProgress ||
      oldDelegate.isArmed != isArmed;
}
