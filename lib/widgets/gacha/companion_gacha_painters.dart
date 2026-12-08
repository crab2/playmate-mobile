import 'package:flutter/material.dart';

/// 心愿匹配舞台极简静态氛围背景画笔：仅保留克制的顶部柔色底衬，切卡与切换心愿时不产生脉冲闪光或扫光。
class GachaStageBackdropPainter extends CustomPainter {
  const GachaStageBackdropPainter({
    required this.accentColor,
    required this.secondaryColor,
  });

  final Color accentColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final auraPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.32),
        radius: 0.92,
        colors: [
          accentColor.withValues(alpha: 0.10),
          secondaryColor.withValues(alpha: 0.035),
          Colors.transparent,
        ],
        stops: const [0, 0.48, 1],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), auraPaint);
  }

  @override
  bool shouldRepaint(covariant GachaStageBackdropPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.secondaryColor != secondaryColor;
}

/// 翻牌过渡期的极简暗色卡背画笔（无扫光与光影闪烁特效）。
class MysteryCardBackPainter extends CustomPainter {
  const MysteryCardBackPainter({
    required this.accentColor,
    required this.secondaryColor,
  });

  final Color accentColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    final frameRect = Rect.fromLTWH(10, 10, size.width - 20, size.height - 20);
    final framePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 0.9
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(
      RRect.fromRectAndRadius(frameRect, const Radius.circular(14)),
      framePaint,
    );

    final ringPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.18)
      ..strokeWidth = 0.9
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, size.width * 0.24, ringPaint);
  }

  @override
  bool shouldRepaint(covariant MysteryCardBackPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.secondaryColor != secondaryColor;
}
