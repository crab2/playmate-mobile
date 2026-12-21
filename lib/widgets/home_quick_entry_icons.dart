import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 四类首页快捷入口的标识枚举。
enum HomeQuickEntryType { beauty, tech, supply, custom }

/// 绘制高光泽 3D 轻拟物风格的首页快捷入口图标（支持任意像素密度无损缩放）。
class HomeQuickEntryGlossyIcon extends StatelessWidget {
  const HomeQuickEntryGlossyIcon({
    super.key,
    required this.type,
    this.size = 40,
  });

  final HomeQuickEntryType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _QuickEntry3DIconPainter(type)),
    );
  }
}

class _QuickEntry3DIconPainter extends CustomPainter {
  const _QuickEntry3DIconPainter(this.type);

  final HomeQuickEntryType type;

  @override
  void paint(Canvas canvas, Size size) {
    switch (type) {
      case HomeQuickEntryType.beauty:
        _paintBeautyHearts(canvas, size);
      case HomeQuickEntryType.tech:
        _paintTechShield(canvas, size);
      case HomeQuickEntryType.supply:
        _paintSupplyChest(canvas, size);
      case HomeQuickEntryType.custom:
        _paintCustomConcierge(canvas, size);
    }
  }

  Path _heartPath(Offset center, double scale) {
    final cx = center.dx;
    final cy = center.dy;
    return Path()
      ..moveTo(cx, cy + 12.2 * scale)
      ..cubicTo(
        cx - 14.5 * scale,
        cy + 3.5 * scale,
        cx - 15.6 * scale,
        cy - 8.2 * scale,
        cx - 7.4 * scale,
        cy - 10.6 * scale,
      )
      ..cubicTo(
        cx - 3.2 * scale,
        cy - 11.8 * scale,
        cx - 0.6 * scale,
        cy - 8.8 * scale,
        cx,
        cy - 6.2 * scale,
      )
      ..cubicTo(
        cx + 0.6 * scale,
        cy - 8.8 * scale,
        cx + 3.2 * scale,
        cy - 11.8 * scale,
        cx + 7.4 * scale,
        cy - 10.6 * scale,
      )
      ..cubicTo(
        cx + 15.6 * scale,
        cy - 8.2 * scale,
        cx + 14.5 * scale,
        cy + 3.5 * scale,
        cx,
        cy + 12.2 * scale,
      )
      ..close();
  }

  void _paintBeautyHearts(Canvas canvas, Size s) {
    final u = s.width / 40.0;
    // 底部柔和粉红环境反光
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(20 * u, 35.5 * u),
        width: 22 * u,
        height: 5.5 * u,
      ),
      Paint()
        ..color = const Color(0x36F43F5E)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // 主 3D 糖果粉爱心（微倾 -5 度）
    canvas.save();
    canvas.translate(18.2 * u, 19.8 * u);
    canvas.rotate(-0.09);
    final mainHeart = _heartPath(Offset.zero, 1.06 * u);
    final mainBounds = Rect.fromCenter(
      center: Offset.zero,
      width: 30 * u,
      height: 26 * u,
    );
    canvas.drawPath(
      mainHeart,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.38, -0.45),
          radius: 1.05,
          colors: [
            Color(0xFFFFB4CC),
            Color(0xFFFF4D88),
            Color(0xFFD81B60),
          ],
          stops: [0.0, 0.54, 1.0],
        ).createShader(mainBounds),
    );
    // 顶部左叶弧形高光
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-6.4 * u, -6.2 * u),
        width: 6.4 * u,
        height: 3.3 * u,
      ),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.90),
            Colors.white.withValues(alpha: 0.12),
          ],
        ).createShader(Rect.fromLTWH(-10 * u, -9 * u, 8 * u, 5 * u)),
    );
    canvas.restore();

    // 右下依偎的小 3D 蜜桃粉爱心
    canvas.save();
    canvas.translate(27.2 * u, 25.4 * u);
    canvas.rotate(0.22);
    final subHeart = _heartPath(Offset.zero, 0.54 * u);
    final subBounds = Rect.fromCenter(
      center: Offset.zero,
      width: 16 * u,
      height: 14 * u,
    );
    canvas.drawPath(
      subHeart.shift(Offset(-0.8 * u, 1.0 * u)),
      Paint()
        ..color = const Color(0x38880E4F)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );
    canvas.drawPath(
      subHeart,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.45),
          radius: 1.05,
          colors: [
            Color(0xFFFFDAE6),
            Color(0xFFFF7AA8),
            Color(0xFFEC4899),
          ],
          stops: [0.0, 0.55, 1.0],
        ).createShader(subBounds),
    );
    canvas.drawCircle(
      Offset(-3.0 * u, -3.1 * u),
      1.3 * u,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.restore();

    // 右上闪耀四角星芒
    _paintSparkle(canvas, Offset(31.2 * u, 9.6 * u), 3.4 * u, Colors.white);
  }

  void _paintTechShield(Canvas canvas, Size s) {
    final u = s.width / 40.0;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(20 * u, 35.5 * u),
        width: 21 * u,
        height: 5.5 * u,
      ),
      Paint()
        ..color = const Color(0x340284C7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    Path shield(double inset) {
      final l = (7.2 + inset) * u;
      final r = (32.8 - inset) * u;
      final t = (5.4 + inset * 0.9) * u;
      final b = (34.4 - inset * 1.05) * u;
      final midY = 19.6 * u;
      return Path()
        ..moveTo(20 * u, t)
        ..quadraticBezierTo(26.5 * u, t + 2.0 * u, r, t + 3.4 * u)
        ..lineTo(r - 0.8 * u, midY)
        ..quadraticBezierTo(r - 1.8 * u, 28.4 * u, 20 * u, b)
        ..quadraticBezierTo(l + 1.8 * u, 28.4 * u, l + 0.8 * u, midY)
        ..lineTo(l, t + 3.4 * u)
        ..quadraticBezierTo(13.5 * u, t + 2.0 * u, 20 * u, t)
        ..close();
    }

    final outer = shield(0);
    final outerRect = Rect.fromLTWH(6 * u, 5 * u, 28 * u, 30 * u);
    // 银蓝倒角外框
    canvas.drawPath(
      outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF8FAFC),
            Color(0xFFBAE6FD),
            Color(0xFF60A5FA),
          ],
          stops: [0.0, 0.52, 1.0],
        ).createShader(outerRect),
    );
    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9 * u
        ..color = Colors.white.withValues(alpha: 0.92),
    );

    // 内部电光蓝宝石盾面
    final inner = shield(2.5);
    canvas.drawPath(
      inner,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF38BDF8),
            Color(0xFF0284C7),
            Color(0xFF1D4ED8),
          ],
          stops: [0.0, 0.55, 1.0],
        ).createShader(outerRect),
    );

    // 盾面斜切玻璃反光带
    canvas.save();
    canvas.clipPath(inner);
    canvas.drawPath(
      Path()
        ..moveTo(8 * u, 7 * u)
        ..lineTo(23 * u, 7 * u)
        ..lineTo(14 * u, 27 * u)
        ..lineTo(6 * u, 22 * u)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.20),
    );
    canvas.restore();

    // 中央竞技闪电星徽
    final bolt = Path()
      ..moveTo(21.8 * u, 11.4 * u)
      ..lineTo(14.8 * u, 20.4 * u)
      ..lineTo(19.3 * u, 20.4 * u)
      ..lineTo(17.7 * u, 27.8 * u)
      ..lineTo(25.2 * u, 18.4 * u)
      ..lineTo(20.6 * u, 18.4 * u)
      ..close();
    canvas.drawPath(
      bolt.shift(Offset(0, 1.0 * u)),
      Paint()..color = const Color(0x400C4A6E),
    );
    canvas.drawPath(
      bolt,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Colors.white, Color(0xFFFEF08A)],
        ).createShader(Rect.fromLTWH(14 * u, 11 * u, 12 * u, 18 * u)),
    );
  }

  void _paintSupplyChest(Canvas canvas, Size s) {
    final u = s.width / 40.0;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(20 * u, 35.5 * u),
        width: 23 * u,
        height: 5.5 * u,
      ),
      Paint()
        ..color = const Color(0x330D9488)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // 箱体下半部（立体薄荷翡翠绿）
    final bodyRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(7.4 * u, 17.5 * u, 25.2 * u, 15.8 * u),
      topLeft: Radius.circular(3.5 * u),
      topRight: Radius.circular(3.5 * u),
      bottomLeft: Radius.circular(6.5 * u),
      bottomRight: Radius.circular(6.5 * u),
    );
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF34D399),
            Color(0xFF0D9488),
            Color(0xFF0F766E),
          ],
        ).createShader(bodyRect.outerRect),
    );

    // 箱缝内部透出的金色能量微光
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(8.6 * u, 15.8 * u, 22.8 * u, 3.0 * u),
        Radius.circular(2 * u),
      ),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFFFDE047)],
        ).createShader(Rect.fromLTWH(8 * u, 15 * u, 24 * u, 4 * u)),
    );

    // 箱盖上半部（高光清透薄荷青）
    final lidRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(6.6 * u, 8.2 * u, 26.8 * u, 8.8 * u),
      topLeft: Radius.circular(6.2 * u),
      topRight: Radius.circular(6.2 * u),
      bottomLeft: Radius.circular(2.6 * u),
      bottomRight: Radius.circular(2.6 * u),
    );
    canvas.drawRRect(
      lidRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFA7F3D0),
            Color(0xFF2DD4BF),
            Color(0xFF0D9488),
          ],
        ).createShader(lidRect.outerRect),
    );
    // 箱盖顶部胶囊高光
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(10.2 * u, 9.8 * u, 11.5 * u, 2.2 * u),
        Radius.circular(99 * u),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.72),
    );

    // 左右战术金属护条
    for (final x in [11.4 * u, 26.2 * u]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 8.6 * u, 2.4 * u, 24.4 * u),
          Radius.circular(1.2 * u),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.34),
      );
    }

    // 中央发光能量菱形晶石锁扣
    final gemCenter = Offset(20 * u, 18.8 * u);
    final gem = Path()
      ..moveTo(gemCenter.dx, gemCenter.dy - 5.2 * u)
      ..lineTo(gemCenter.dx + 4.6 * u, gemCenter.dy)
      ..lineTo(gemCenter.dx, gemCenter.dy + 5.2 * u)
      ..lineTo(gemCenter.dx - 4.6 * u, gemCenter.dy)
      ..close();
    canvas.drawPath(
      gem,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFBEB), Color(0xFFFACC15), Color(0xFFD97706)],
        ).createShader(Rect.fromCenter(center: gemCenter, width: 10 * u, height: 11 * u)),
    );
    canvas.drawPath(
      gem,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1 * u
        ..color = Colors.white,
    );
  }

  void _paintCustomConcierge(Canvas canvas, Size s) {
    final u = s.width / 40.0;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(20 * u, 35.5 * u),
        width: 22 * u,
        height: 5.5 * u,
      ),
      Paint()
        ..color = const Color(0x367C3AED)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // 外环立体耳机头梁
    final bandRect = Rect.fromCircle(center: Offset(20 * u, 20.5 * u), radius: 12.2 * u);
    canvas.drawArc(
      bandRect,
      math.pi * 1.05,
      math.pi * 0.90,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2 * u
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF5F3FF), Color(0xFFC4B5FD), Color(0xFF7C3AED)],
        ).createShader(bandRect),
    );

    // 中央皇家紫宝石球体徽章
    final orbCenter = Offset(20 * u, 21.4 * u);
    final orbRect = Rect.fromCircle(center: orbCenter, radius: 9.8 * u);
    canvas.drawCircle(
      orbCenter,
      9.8 * u,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.42),
          radius: 1.08,
          colors: [
            Color(0xFFD8B4FE),
            Color(0xFF7C3AED),
            Color(0xFF4C1D95),
          ],
          stops: [0.0, 0.58, 1.0],
        ).createShader(orbRect),
    );
    // 球体左上高光
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(16.5 * u, 16.4 * u),
        width: 5.4 * u,
        height: 2.6 * u,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.62),
    );

    // 左右立体耳罩
    for (final x in [7.2 * u, 28.6 * u]) {
      final cup = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 17.6 * u, 4.2 * u, 9.0 * u),
        Radius.circular(2.2 * u),
      );
      canvas.drawRRect(
        cup,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFDDD6FE), Color(0xFFA78BFA)],
          ).createShader(cup.outerRect),
      );
    }

    // 中央定制星冠图案
    _paintStar(canvas, Offset(20 * u, 21.6 * u), 5.0 * u, 2.3 * u);
  }

  void _paintStar(Canvas canvas, Offset c, double outerR, double innerR) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? outerR : innerR;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(c.dx + math.cos(angle) * r, c.dy + math.sin(angle) * r);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Colors.white, Color(0xFFFDE047)],
        ).createShader(Rect.fromCircle(center: c, radius: outerR)),
    );
  }

  void _paintSparkle(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _QuickEntry3DIconPainter oldDelegate) =>
      oldDelegate.type != type;
}
