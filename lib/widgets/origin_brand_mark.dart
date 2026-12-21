import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// 起源电竞矢量品牌标识（扁平化 Apple Squircle 风格）：
/// 纯色圆角方徽 + 深炭黑几何 O 型战徽，无渐变、无高光蒙层、无发光阴影。
class OriginBrandMark extends StatelessWidget {
  const OriginBrandMark({super.key, required this.size, this.companion = false});

  final double size;
  final bool companion;

  @override
  Widget build(BuildContext context) {
    final isCompanion =
        companion ||
        Theme.of(context).colorScheme.primary == CompanionColors.accent;
    final radius = (size * 0.25).clamp(8.0, 18.0);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          color: isCompanion ? CompanionColors.accent : OriginColors.signal,
        ),
        child: CustomPaint(
          painter: _OriginEmblemPainter(
            glyphColor: isCompanion ? Colors.white : const Color(0xFF1C1C1E),
          ),
        ),
      ),
    );
  }
}

class _OriginEmblemPainter extends CustomPainter {
  const _OriginEmblemPainter({required this.glyphColor});

  final Color glyphColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final unit = math.min(size.width, size.height);

    // 起源电竞经典八角 C 形能量环（右上斜切开口）
    final ringRadius = unit * 0.285;
    final strokeWidth = (unit * 0.125).clamp(2.4, 7.0);
    final ringPaint = Paint()
      ..color = glyphColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final rect = Rect.fromCircle(center: Offset(cx, cy), radius: ringRadius);
    canvas.drawArc(
      rect,
      0.26, // 右下起笔
      math.pi * 1.68, // 留出右上锐利缺口
      false,
      ringPaint,
    );

    // 右上速度能量切点
    final sparkCenter = Offset(
      cx + math.cos(-0.56) * ringRadius,
      cy + math.sin(-0.56) * ringRadius,
    );
    final sparkR = strokeWidth * 0.44;
    final sparkPath = Path()
      ..moveTo(sparkCenter.dx, sparkCenter.dy - sparkR * 1.15)
      ..lineTo(sparkCenter.dx + sparkR * 1.15, sparkCenter.dy)
      ..lineTo(sparkCenter.dx, sparkCenter.dy + sparkR * 1.15)
      ..lineTo(sparkCenter.dx - sparkR * 1.15, sparkCenter.dy)
      ..close();
    canvas.drawPath(sparkPath, Paint()..color = glyphColor);

    // 核心菱形能量核
    final coreR = unit * 0.108;
    final corePath = Path()
      ..moveTo(cx, cy - coreR)
      ..lineTo(cx + coreR, cy)
      ..lineTo(cx, cy + coreR)
      ..lineTo(cx - coreR, cy)
      ..close();
    canvas.drawPath(corePath, Paint()..color = glyphColor);
  }

  @override
  bool shouldRepaint(covariant _OriginEmblemPainter oldDelegate) =>
      oldDelegate.glyphColor != glyphColor;
}
