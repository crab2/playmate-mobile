import 'package:flutter/material.dart';

/// 心愿匹配舞台扁平背景画笔（纯平无渐变光晕）。
class GachaStageBackdropPainter extends CustomPainter {
  const GachaStageBackdropPainter({
    required this.accentColor,
    required this.secondaryColor,
  });

  final Color accentColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(covariant GachaStageBackdropPainter oldDelegate) => false;
}

/// 翻牌过渡期的极简扁平卡背画笔（无扫光与渐变特效）。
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
      ..color = const Color(0xFFE5E5EA)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(
      RRect.fromRectAndRadius(frameRect, const Radius.circular(14)),
      framePaint,
    );

    final ringPaint = Paint()
      ..color = const Color(0xFFE5E5EA)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, size.width * 0.24, ringPaint);
  }

  @override
  bool shouldRepaint(covariant MysteryCardBackPainter oldDelegate) => false;
}
