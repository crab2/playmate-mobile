import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'leaderboard_track_theme.dart';

/// 四大榜单独立舞台矢量美术与粒子动态绘制器。
/// 结合环境流动相位 [phase] 与陀螺仪姿态 [tiltX]/[tiltY]/[energy] 渲染多层景深视差。
class LeaderboardStageArtPainter extends CustomPainter {
  const LeaderboardStageArtPainter({
    required this.theme,
    required this.phase,
    required this.tiltX,
    required this.tiltY,
    required this.energy,
  });

  final LeaderboardTrackVisualTheme theme;
  final double phase;
  final double tiltX;
  final double tiltY;
  final double energy;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final deepShift = Offset(-tiltX * 14.0, -tiltY * 10.0);
    final midShift = Offset(tiltX * 10.0, tiltY * 7.0);
    final lightShift = Offset(tiltX * 22.0, tiltY * 14.0);

    switch (theme.variant) {
      case LeaderboardArtVariant.imperialGold:
        _paintImperialGold(canvas, size, deepShift, midShift, lightShift);
      case LeaderboardArtVariant.astralPrism:
        _paintAstralPrism(canvas, size, deepShift, midShift, lightShift);
      case LeaderboardArtVariant.kineticCyber:
        _paintKineticCyber(canvas, size, deepShift, midShift, lightShift);
      case LeaderboardArtVariant.celestialCrystal:
        _paintCelestialCrystal(canvas, size, deepShift, midShift, lightShift);
    }

    _paintCornerOrnaments(canvas, size);
  }

  /// 1. 王牌榜：金耀殿堂（太阳神放射光束 + 皇家菱格金箔网纹 + 漂浮金箔火星）
  void _paintImperialGold(
    Canvas canvas,
    Size size,
    Offset deepShift,
    Offset midShift,
    Offset lightShift,
  ) {
    final origin = Offset(
      size.width * 0.5 + lightShift.dx * 0.9,
      -size.height * 0.08 + lightShift.dy * 0.4,
    );
    final maxRadius = size.longestSide * 1.15;

    // 太阳神放射射线（12 道慢速旋转暖金光束）
    final baseAngle = phase * math.pi * 2 * 0.12 + tiltX * 0.14;
    const rayCount = 12;
    for (var i = 0; i < rayCount; i++) {
      final a1 = baseAngle + (i * math.pi * 2 / rayCount);
      final a2 = a1 + (math.pi / rayCount) * 0.52;
      final rayPath = Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(
          origin.dx + math.cos(a1) * maxRadius,
          origin.dy + math.sin(a1) * maxRadius,
        )
        ..lineTo(
          origin.dx + math.cos(a2) * maxRadius,
          origin.dy + math.sin(a2) * maxRadius,
        )
        ..close();

      final rayAlpha = (i.isEven ? 0.13 : 0.07) + energy * 0.05;
      final rayPaint = Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 1.0,
          colors: [
            theme.glowColor.withValues(alpha: rayAlpha.clamp(0.0, 0.28)),
            theme.accent.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: origin, radius: maxRadius));
      canvas.drawPath(rayPath, rayPaint);
    }

    // 皇家菱格金箔底纹（深层视差）
    canvas.save();
    canvas.translate(deepShift.dx * 0.6, deepShift.dy * 0.6);
    final latticePaint = Paint()
      ..color = theme.accent.withValues(alpha: 0.075)
      ..strokeWidth = 0.85
      ..style = PaintingStyle.stroke;
    const step = 30.0;
    for (double x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height * 0.62, size.height),
        latticePaint,
      );
      canvas.drawLine(
        Offset(x + size.height * 0.62, 0),
        Offset(x, size.height),
        latticePaint,
      );
    }
    canvas.restore();

    // 顶部王冠暖金聚光晕
    final haloCenter = Offset(
      size.width * 0.5 + lightShift.dx,
      size.height * 0.44 + lightShift.dy * 0.5,
    );
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFD86B).withValues(alpha: 0.28 + energy * 0.12),
          const Color(0xFFF59E0B).withValues(alpha: 0.08),
          Colors.transparent,
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(
        Rect.fromCircle(center: haloCenter, radius: size.width * 0.48),
      );
    canvas.drawCircle(haloCenter, size.width * 0.48, haloPaint);

    // 漂浮金箔星尘粒子（18 颗缓慢上升闪烁）
    for (var i = 0; i < 18; i++) {
      final seed = i * 1.6180339;
      final xFrac = (seed * 0.37) % 1.0;
      final yFrac = (1.0 - ((seed * 0.29 + phase * (0.45 + (i % 3) * 0.18)) % 1.0));
      final px = xFrac * size.width + midShift.dx * (0.5 + (i % 3) * 0.35);
      final py = yFrac * size.height + midShift.dy * (0.4 + (i % 2) * 0.3);
      final pulse = 0.45 + 0.55 * math.sin((phase * math.pi * 2) + i * 0.9);
      final radius = (1.5 + (i % 3) * 0.9) * (0.85 + pulse * 0.35);

      final motePaint = Paint()
        ..color = (i.isEven ? const Color(0xFFF59E0B) : const Color(0xFFFDE047))
            .withValues(alpha: (0.28 + pulse * 0.45).clamp(0.0, 0.85));
      if (i % 4 == 0) {
        _drawDiamond(canvas, Offset(px, py), radius * 1.6, motePaint);
      } else {
        canvas.drawCircle(Offset(px, py), radius, motePaint);
      }
    }
  }

  /// 2. 星光榜：星穹流彩（极光星云带 + 倾斜星轨环 + 闪烁四角星芒）
  void _paintAstralPrism(
    Canvas canvas,
    Size size,
    Offset deepShift,
    Offset midShift,
    Offset lightShift,
  ) {
    final t = phase * math.pi * 2;

    // 极光星云流彩光带
    final ribbonPath1 = Path()
      ..moveTo(-20 + deepShift.dx, size.height * 0.22 + math.sin(t) * 10)
      ..cubicTo(
        size.width * 0.28 + lightShift.dx * 0.6,
        size.height * 0.04 + math.cos(t) * 14,
        size.width * 0.65 - lightShift.dx * 0.4,
        size.height * 0.36 + math.sin(t + 1.4) * 12,
        size.width + 20 + deepShift.dx,
        size.height * 0.14 + math.cos(t + 0.8) * 10,
      )
      ..lineTo(size.width + 20, size.height * 0.52)
      ..cubicTo(
        size.width * 0.68,
        size.height * 0.62,
        size.width * 0.32,
        size.height * 0.30,
        -20,
        size.height * 0.48,
      )
      ..close();

    final ribbonPaint1 = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFFA855F7).withValues(alpha: 0.16 + energy * 0.08),
          const Color(0xFFEC4899).withValues(alpha: 0.14 + energy * 0.06),
          const Color(0xFF38BDF8).withValues(alpha: 0.11),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(ribbonPath1, ribbonPaint1);

    // 倾斜星轨同心椭圆（受陀螺仪倾角微转）
    canvas.save();
    final orbitCenter = Offset(
      size.width * 0.72 + deepShift.dx * 0.8,
      size.height * 0.24 + deepShift.dy * 0.7,
    );
    canvas.translate(orbitCenter.dx, orbitCenter.dy);
    canvas.rotate(-0.34 + tiltX * 0.16);

    final orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    for (var i = 0; i < 3; i++) {
      final rx = size.width * (0.28 + i * 0.16);
      final ry = size.height * (0.14 + i * 0.09);
      orbitPaint.color = (i.isEven ? theme.accent : theme.secondaryAccent)
          .withValues(alpha: 0.16 - i * 0.035);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
        orbitPaint,
      );

      // 沿轨道运行的高亮星珠
      final beadAngle = t * (i.isEven ? 1 : -1) + i * 2.1;
      final bx = math.cos(beadAngle) * rx;
      final by = math.sin(beadAngle) * ry;
      canvas.drawCircle(
        Offset(bx, by),
        2.6 - i * 0.4,
        Paint()
          ..color = (i == 0
                  ? const Color(0xFFEC4899)
                  : const Color(0xFF8B5CF6))
              .withValues(alpha: 0.75),
      );
    }
    canvas.restore();

    // 16 颗闪烁四角星芒（不同深度与相位）
    for (var i = 0; i < 16; i++) {
      final seed = (i + 1) * 2.39996;
      final xFrac = ((math.sin(seed * 1.7) * 0.5 + 0.5) * 0.92) + 0.04;
      final yFrac = ((math.cos(seed * 1.3) * 0.5 + 0.5) * 0.84) + 0.06;
      final depth = 0.45 + (i % 3) * 0.35;
      final center = Offset(
        xFrac * size.width + midShift.dx * depth,
        yFrac * size.height + midShift.dy * depth,
      );
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 2 + i * 1.15));
      final starSize = (3.4 + (i % 4) * 1.6) * (0.75 + twinkle * 0.45);
      final starColor = switch (i % 3) {
        0 => const Color(0xFF8B5CF6),
        1 => const Color(0xFFEC4899),
        _ => const Color(0xFF38BDF8),
      };
      _drawFourPointStar(
        canvas,
        center,
        starSize,
        Paint()
          ..color = starColor.withValues(
            alpha: (0.28 + twinkle * 0.55 + energy * 0.15).clamp(0.0, 0.92),
          ),
      );
    }
  }

  /// 3. 战报榜：疾风脉冲（战术六边形蜂窝网格 + 高速斜切光刃 + 雷达能量扫描波）
  void _paintKineticCyber(
    Canvas canvas,
    Size size,
    Offset deepShift,
    Offset midShift,
    Offset lightShift,
  ) {
    // 战术六边形蜂窝网格（右上与左下分区，带能量脉动）
    canvas.save();
    canvas.translate(deepShift.dx * 0.7, deepShift.dy * 0.7);
    const hexR = 17.0;
    final dx = hexR * 1.5;
    final dy = hexR * math.sqrt(3);
    final hexStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;

    final cols = (size.width / dx).ceil() + 2;
    final rows = (size.height / dy).ceil() + 2;
    for (var col = 0; col < cols; col++) {
      for (var row = 0; row < rows; row++) {
        final cx = col * dx;
        final cy = row * dy + (col.isOdd ? dy * 0.5 : 0);
        // 仅在右上与边缘区域密集呈现，中间保持通透
        final normX = cx / size.width;
        final normY = cy / size.height;
        final edgeMask = math.max(
          (normX - 0.42).clamp(0.0, 1.0) * (1.1 - normY).clamp(0.0, 1.0),
          (0.35 - normX).clamp(0.0, 1.0) * (normY - 0.35).clamp(0.0, 1.0),
        );
        if (edgeMask <= 0.08) continue;

        final wave =
            0.5 + 0.5 * math.sin(phase * math.pi * 2 - col * 0.45 + row * 0.3);
        final alpha = edgeMask * (0.14 + wave * 0.12 + energy * 0.08);
        hexStroke.color = theme.accent.withValues(alpha: alpha.clamp(0.0, 0.32));
        _drawHexagon(canvas, Offset(cx, cy), hexR - 1.2, hexStroke);

        if (wave > 0.88 && edgeMask > 0.22) {
          canvas.drawPath(
            _hexPath(Offset(cx, cy), hexR - 2.2),
            Paint()
              ..color = OriginColors.signal.withValues(
                alpha: (wave - 0.88) * 1.6,
              ),
          );
        }
      }
    }
    canvas.restore();

    // 高速斜切速度光刃（随陀螺仪水平位移）
    canvas.save();
    canvas.translate(midShift.dx * 1.25, midShift.dy * 0.5);
    for (var i = 0; i < 4; i++) {
      final baseX = size.width * (0.14 + i * 0.24) + ((phase * 44) % 44) - 22;
      final slashWidth = 10.0 + (i % 2) * 14.0;
      final slashPath = Path()
        ..moveTo(baseX + 36, -12)
        ..lineTo(baseX + 36 + slashWidth, -12)
        ..lineTo(baseX - 36 + slashWidth, size.height + 12)
        ..lineTo(baseX - 36, size.height + 12)
        ..close();

      canvas.drawPath(
        slashPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              OriginColors.signal.withValues(alpha: 0.18 + energy * 0.08),
              theme.secondaryAccent.withValues(alpha: 0.04),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );
    }
    canvas.restore();

    // 雷达脉冲扩散环（源自左上徽标区）
    final radarCenter = Offset(38 + lightShift.dx * 0.35, 38 + lightShift.dy * 0.35);
    for (var i = 0; i < 2; i++) {
      final p = (phase + i * 0.5) % 1.0;
      final radius = 20 + p * size.width * 0.52;
      final alpha = (1.0 - p) * (0.24 + energy * 0.10);
      canvas.drawCircle(
        radarCenter,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = theme.accent.withValues(alpha: alpha.clamp(0.0, 0.36)),
      );
    }
  }

  /// 4. 勋章榜：苍穹晶盾（水晶多面体折射 + 荣誉月桂弧光 + 漂浮晶钻微粒）
  void _paintCelestialCrystal(
    Canvas canvas,
    Size size,
    Offset deepShift,
    Offset midShift,
    Offset lightShift,
  ) {
    // 顶部水晶切面几何（随陀螺仪倾角切换明暗折射）
    final lightVecX = tiltX + math.sin(phase * math.pi * 2) * 0.25;
    final lightVecY = tiltY + math.cos(phase * math.pi * 2) * 0.15;

    final facets = <List<Offset>>[
      [
        Offset(0, 0),
        Offset(size.width * 0.34, 0),
        Offset(size.width * 0.18, size.height * 0.36),
      ],
      [
        Offset(size.width * 0.34, 0),
        Offset(size.width * 0.66, 0),
        Offset(size.width * 0.50, size.height * 0.28),
      ],
      [
        Offset(size.width * 0.66, 0),
        Offset(size.width, 0),
        Offset(size.width * 0.84, size.height * 0.38),
      ],
      [
        Offset(size.width, 0),
        Offset(size.width, size.height * 0.54),
        Offset(size.width * 0.84, size.height * 0.38),
      ],
      [
        Offset(0, 0),
        Offset(size.width * 0.18, size.height * 0.36),
        Offset(0, size.height * 0.50),
      ],
    ];

    canvas.save();
    canvas.translate(deepShift.dx * 0.55, deepShift.dy * 0.55);
    for (var i = 0; i < facets.length; i++) {
      final pts = facets[i];
      final path = Path()
        ..moveTo(pts[0].dx, pts[0].dy)
        ..lineTo(pts[1].dx, pts[1].dy)
        ..lineTo(pts[2].dx, pts[2].dy)
        ..close();

      // 根据切面法向与陀螺仪光线夹角计算折射明暗
      final facetNormalX = (i - 2) * 0.42;
      final facetNormalY = i.isEven ? -0.35 : 0.35;
      final specular = ((facetNormalX * lightVecX + facetNormalY * lightVecY) * 0.5 + 0.5)
          .clamp(0.0, 1.0);
      final facetColor = i.isEven ? theme.accent : theme.secondaryAccent;

      canvas.drawPath(
        path,
        Paint()
          ..color = facetColor.withValues(
            alpha: (0.045 + specular * 0.13 + energy * 0.05).clamp(0.0, 0.24),
          ),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = Colors.white.withValues(alpha: 0.35 + specular * 0.35),
      );
    }
    canvas.restore();

    // 荣誉月桂同心圆弧（围绕领奖台中心）
    final arcCenter = Offset(
      size.width * 0.5 + lightShift.dx * 0.5,
      size.height * 0.62 + lightShift.dy * 0.4,
    );
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 3; i++) {
      final radius = size.width * (0.28 + i * 0.11);
      arcPaint.color = (i == 1 ? theme.secondaryAccent : theme.accent)
          .withValues(alpha: 0.18 - i * 0.04);
      final rect = Rect.fromCircle(center: arcCenter, radius: radius);
      canvas.drawArc(rect, math.pi * 1.12, math.pi * 0.76, false, arcPaint);
    }

    // 14 颗悬浮晶钻微粒
    for (var i = 0; i < 14; i++) {
      final seed = (i + 1) * 1.91;
      final xFrac = ((math.cos(seed * 1.4) * 0.5 + 0.5) * 0.90) + 0.05;
      final yFrac =
          (1.0 - ((seed * 0.23 + phase * (0.3 + (i % 3) * 0.12)) % 1.0));
      final pt = Offset(
        xFrac * size.width + midShift.dx * (0.5 + (i % 3) * 0.28),
        yFrac * size.height + midShift.dy * (0.4 + (i % 2) * 0.25),
      );
      final shimmer = 0.4 + 0.6 * math.sin(phase * math.pi * 2 + i * 1.3);
      _drawDiamond(
        canvas,
        pt,
        2.6 + (i % 3) * 1.2,
        Paint()
          ..color = (i.isEven ? theme.glowColor : theme.secondaryAccent)
              .withValues(alpha: (0.24 + shimmer * 0.44).clamp(0.0, 0.78)),
      );
    }
  }

  /// 精致四角工艺边框点缀（按主题定制）
  void _paintCornerOrnaments(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = theme.accent.withValues(alpha: 0.26)
      ..strokeWidth = 1.3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const inset = 10.0;
    const len = 14.0;

    // 左上
    canvas.drawPath(
      Path()
        ..moveTo(inset, inset + len)
        ..lineTo(inset, inset)
        ..lineTo(inset + len, inset),
      paint,
    );
    // 右上
    canvas.drawPath(
      Path()
        ..moveTo(size.width - inset - len, inset)
        ..lineTo(size.width - inset, inset)
        ..lineTo(size.width - inset, inset + len),
      paint,
    );
    // 左下
    canvas.drawPath(
      Path()
        ..moveTo(inset, size.height - inset - len)
        ..lineTo(inset, size.height - inset)
        ..lineTo(inset + len, size.height - inset),
      paint,
    );
    // 右下
    canvas.drawPath(
      Path()
        ..moveTo(size.width - inset - len, size.height - inset)
        ..lineTo(size.width - inset, size.height - inset)
        ..lineTo(size.width - inset, size.height - inset - len),
      paint,
    );
  }

  void _drawDiamond(Canvas canvas, Offset center, double radius, Paint paint) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + radius * 0.72, center.dy)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - radius * 0.72, center.dy)
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawFourPointStar(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint,
  ) {
    final inner = radius * 0.24;
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + inner,
        center.dy - inner,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + inner,
        center.dy + inner,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - inner,
        center.dy + inner,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - inner,
        center.dy - inner,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  Path _hexPath(Offset center, double radius) {
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final angle = (math.pi / 3) * i;
      final pt = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    return path;
  }

  void _drawHexagon(Canvas canvas, Offset center, double radius, Paint paint) {
    canvas.drawPath(_hexPath(center, radius), paint);
  }

  @override
  bool shouldRepaint(covariant LeaderboardStageArtPainter oldDelegate) =>
      oldDelegate.theme.variant != theme.variant ||
      oldDelegate.phase != phase ||
      oldDelegate.tiltX != tiltX ||
      oldDelegate.tiltY != tiltY ||
      oldDelegate.energy != energy;
}

/// 随陀螺仪倾角和切榜扫光流动的全息/金属折射光膜层。
class LeaderboardHolographicSheenPainter extends CustomPainter {
  const LeaderboardHolographicSheenPainter({
    required this.theme,
    required this.tiltX,
    required this.tiltY,
    required this.energy,
    required this.sweepProgress,
  });

  final LeaderboardTrackVisualTheme theme;
  final double tiltX;
  final double tiltY;
  final double energy;
  final double sweepProgress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    // 1. 陀螺仪驱动的实时金属全息斜向折射带
    final tiltBandCenter = (tiltX * 0.72 + tiltY * 0.34).clamp(-1.0, 1.0);
    final tiltOpacity = (0.28 + energy * 0.45 + (tiltX.abs() + tiltY.abs()) * 0.22)
        .clamp(0.0, 0.85);
    if (tiltOpacity > 0.05) {
      final begin = Alignment(-1.4 + tiltBandCenter * 1.1, -1.0 + tiltY * 0.4);
      final end = Alignment(0.4 + tiltBandCenter * 1.1, 1.0 + tiltY * 0.4);
      final sheenPaint = Paint()
        ..shader = LinearGradient(
          begin: begin,
          end: end,
          colors: [
            for (final c in theme.hologramColors)
              c.withValues(alpha: (c.a * tiltOpacity).clamp(0.0, 1.0)),
          ],
        ).createShader(rect);
      canvas.drawRect(rect, sheenPaint);
    }

    // 2. 切榜/入场瞬间的华丽斜向扫光条
    if (sweepProgress > 0.01 && sweepProgress < 0.99) {
      final sweepX = -0.6 + sweepProgress * 2.2;
      final sweepAlpha = math.sin(sweepProgress * math.pi) * 0.82;
      final sweepPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment(sweepX - 0.38, -0.9),
          end: Alignment(sweepX + 0.38, 0.9),
          colors: [
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: sweepAlpha * 0.75),
            theme.glowColor.withValues(alpha: sweepAlpha * 0.35),
            Colors.white.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.46, 0.62, 1.0],
        ).createShader(rect);
      canvas.drawRect(rect, sweepPaint);
    }

    // 3. 随倾角定向亮起的顶部边缘金属反光棱线
    final rimX = (0.5 + tiltX * 0.42).clamp(0.08, 0.92);
    final rimPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(rimX * 2 - 1.6, 0),
        end: Alignment(rimX * 2 - 0.4, 0),
        colors: [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.75 + energy * 0.2),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 2.4))
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(14, 1.0), Offset(size.width - 14, 1.0), rimPaint);
  }

  @override
  bool shouldRepaint(covariant LeaderboardHolographicSheenPainter oldDelegate) =>
      oldDelegate.theme.variant != theme.variant ||
      oldDelegate.tiltX != tiltX ||
      oldDelegate.tiltY != tiltY ||
      oldDelegate.energy != energy ||
      oldDelegate.sweepProgress != sweepProgress;
}

/// 四大榜单独立动态徽标（旋转太阳光轮 / 星芒双环 / 雷达战徽 / 晶盾折射）。
class LeaderboardEmblemOrb extends StatelessWidget {
  const LeaderboardEmblemOrb({
    super.key,
    required this.theme,
    required this.phase,
    required this.energy,
    this.size = 48,
  });

  final LeaderboardTrackVisualTheme theme;
  final double phase;
  final double energy;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isLime = theme.variant == LeaderboardArtVariant.kineticCyber;
    final pulse = 0.5 + 0.5 * math.sin(phase * math.pi * 2);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 外层主题定制动态光环
          CustomPaint(
            size: Size.square(size),
            painter: _EmblemRingPainter(
              theme: theme,
              phase: phase,
              energy: energy,
            ),
          ),
          // 中心珠宝/金属质感实体圆徽
          Container(
            width: size * 0.76,
            height: size * 0.76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isLime
                    ? const [Color(0xFFDDFD6A), OriginColors.signal]
                    : [
                        theme.activeTabGradient.first,
                        theme.activeTabGradient.last,
                      ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.85),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: theme.glowColor.withValues(
                    alpha: (0.28 + pulse * 0.16 + energy * 0.18).clamp(0.0, 0.65),
                  ),
                  blurRadius: 12 + pulse * 4,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                theme.emblemIcon,
                size: size * 0.42,
                color: isLime ? OriginColors.ink : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmblemRingPainter extends CustomPainter {
  const _EmblemRingPainter({
    required this.theme,
    required this.phase,
    required this.energy,
  });

  final LeaderboardTrackVisualTheme theme;
  final double phase;
  final double energy;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.47;
    final angle = phase * math.pi * 2;

    switch (theme.variant) {
      case LeaderboardArtVariant.imperialGold:
        // 旋转太阳金芒刻度环
        final tickPaint = Paint()
          ..color = theme.accent.withValues(alpha: 0.55 + energy * 0.25)
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 12; i++) {
          final a = angle + i * (math.pi * 2 / 12);
          final inner = radius - (i.isEven ? 3.5 : 2.0);
          canvas.drawLine(
            Offset(center.dx + math.cos(a) * inner, center.dy + math.sin(a) * inner),
            Offset(center.dx + math.cos(a) * radius, center.dy + math.sin(a) * radius),
            tickPaint,
          );
        }
      case LeaderboardArtVariant.astralPrism:
        // 双色星轨弧线 + 环绕星点
        final arcPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            transform: GradientRotation(angle),
            colors: [
              theme.accent.withValues(alpha: 0.0),
              theme.accent.withValues(alpha: 0.8),
              theme.secondaryAccent.withValues(alpha: 0.85),
              theme.accent.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius));
        canvas.drawCircle(center, radius, arcPaint);
        final dot = Offset(
          center.dx + math.cos(angle) * radius,
          center.dy + math.sin(angle) * radius,
        );
        canvas.drawCircle(dot, 2.3, Paint()..color = theme.secondaryAccent);
      case LeaderboardArtVariant.kineticCyber:
        // 战术分段扫描环
        final segPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..color = theme.accent.withValues(alpha: 0.65);
        final rect = Rect.fromCircle(center: center, radius: radius);
        for (var i = 0; i < 3; i++) {
          canvas.drawArc(
            rect,
            angle + i * (math.pi * 2 / 3),
            math.pi * 0.42,
            false,
            segPaint,
          );
        }
      case LeaderboardArtVariant.celestialCrystal:
        // 八边形晶钻折射环
        final poly = Path();
        for (var i = 0; i < 8; i++) {
          final a = angle * 0.5 + i * (math.pi / 4);
          final pt = Offset(
            center.dx + math.cos(a) * radius,
            center.dy + math.sin(a) * radius,
          );
          if (i == 0) {
            poly.moveTo(pt.dx, pt.dy);
          } else {
            poly.lineTo(pt.dx, pt.dy);
          }
        }
        poly.close();
        canvas.drawPath(
          poly,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..color = theme.accent.withValues(alpha: 0.58),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _EmblemRingPainter oldDelegate) =>
      oldDelegate.theme.variant != theme.variant ||
      oldDelegate.phase != phase ||
      oldDelegate.energy != energy;
}
