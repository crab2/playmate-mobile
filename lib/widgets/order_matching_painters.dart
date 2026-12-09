import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'twitch_discovery_ui.dart';

/// 订单「匹配中」卡片背景极光流动、斜向流光扫掠与边缘微光绘制器（方案 B）。
class OrderMatchingAuroraPainter extends CustomPainter {
  OrderMatchingAuroraPainter({
    required this.elapsedSeconds,
    required this.animated,
    this.borderRadius = 14.0,
  }) : super(repaint: elapsedSeconds);

  final ValueListenable<double> elapsedSeconds;
  final bool animated;
  final double borderRadius;

  double get currentSeconds => elapsedSeconds.value;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = elapsedSeconds.value;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(borderRadius));

    canvas.save();
    canvas.clipRRect(rrect);

    // 1. 深色毛玻璃底面
    canvas.drawRect(
      rect,
      Paint()..color = TwitchDiscoveryColors.cardBg,
    );

    // 2. 左上极光紫 → 薄荷青流动光晕（周期 4.4s）
    final a1 = t * (2 * math.pi / 4.4);
    final orb1Center = Offset(
      size.width * 0.16 - (animated ? math.sin(a1) * 18.0 : 0.0),
      size.height * 0.10 + (animated ? math.cos(a1) * 9.0 : 0.0),
    );
    final orb1Radius = math.max(size.width * 0.46, 128.0);
    final orb1Alpha = animated ? 0.80 + 0.20 * ((math.sin(a1) + 1) * 0.5) : 0.85;
    canvas.drawCircle(
      orb1Center,
      orb1Radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            TwitchDiscoveryColors.violet.withValues(alpha: 0.36 * orb1Alpha),
            TwitchDiscoveryColors.supportMint.withValues(alpha: 0.13 * orb1Alpha),
            Colors.transparent,
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(Rect.fromCircle(center: orb1Center, radius: orb1Radius))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );

    // 3. 右下荧光青柠 → 薄荷青反向极光晕（周期 5.0s）
    final a2 = t * (2 * math.pi / 5.0) + 1.1;
    final orb2Center = Offset(
      size.width * 0.85 + (animated ? math.sin(a2) * 18.0 : 0.0),
      size.height * 0.90 - (animated ? math.cos(a2) * 8.0 : 0.0),
    );
    final orb2Radius = math.max(size.width * 0.44, 120.0);
    final orb2Alpha = animated ? 0.68 + 0.30 * ((math.cos(a2) + 1) * 0.5) : 0.78;
    canvas.drawCircle(
      orb2Center,
      orb2Radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            OriginColors.signal.withValues(alpha: 0.20 * orb2Alpha),
            TwitchDiscoveryColors.supportMint.withValues(alpha: 0.17 * orb2Alpha),
            Colors.transparent,
          ],
          stops: const [0.0, 0.46, 1.0],
        ).createShader(Rect.fromCircle(center: orb2Center, radius: orb2Radius))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );

    // 4. 斜向镜面流光扫掠（周期 2.9s，轻盈掠过不降低文字对比度）
    if (animated) {
      final sweepPhase = (t % 2.9) / 2.9;
      if (sweepPhase < 0.84) {
        final u = sweepPhase / 0.84;
        final eased = Curves.easeInOut.transform(u);
        final env = math.sin(u * math.pi);
        final bandWidth = size.width * 0.52;
        final startX = -bandWidth + (size.width + bandWidth * 2) * eased;
        canvas.save();
        canvas.translate(startX, 0);
        canvas.skew(-0.30, 0);
        final bandRect = Rect.fromLTWH(0, -16, bandWidth, size.height + 32);
        canvas.drawRect(
          bandRect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Colors.transparent,
                TwitchDiscoveryColors.violetText.withValues(alpha: 0.06 * env),
                TwitchDiscoveryColors.supportMint.withValues(alpha: 0.13 * env),
                OriginColors.signal.withValues(alpha: 0.09 * env),
                Colors.transparent,
              ],
              stops: const [0.0, 0.28, 0.50, 0.68, 1.0],
            ).createShader(bandRect),
        );
        canvas.restore();
      }
    }

    canvas.restore();

    // 5. 基础紫韵外框 + 旋转边缘流光高光
    final borderRRect = rrect.deflate(0.6);
    canvas.drawRRect(
      borderRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = TwitchDiscoveryColors.violetText.withValues(alpha: 0.46),
    );

    if (animated) {
      final rimAngle = (t % 3.6) / 3.6 * 2 * math.pi;
      canvas.drawRRect(
        borderRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..shader = SweepGradient(
            transform: GradientRotation(rimAngle),
            colors: [
              Colors.transparent,
              Colors.transparent,
              TwitchDiscoveryColors.violet.withValues(alpha: 0.45),
              TwitchDiscoveryColors.supportMint.withValues(alpha: 0.78),
              OriginColors.signal.withValues(alpha: 0.92),
              Colors.transparent,
            ],
            stops: const [0.0, 0.58, 0.72, 0.86, 0.95, 1.0],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(covariant OrderMatchingAuroraPainter oldDelegate) =>
      oldDelegate.elapsedSeconds != elapsedSeconds ||
      oldDelegate.animated != animated ||
      oldDelegate.borderRadius != borderRadius;
}

/// 44×44 紧凑型「匹配检索」同心雷达扫描信标绘制器（方案 B）。
class OrderMatchingRadarPainter extends CustomPainter {
  OrderMatchingRadarPainter({
    required this.elapsedSeconds,
    required this.animated,
  }) : super(repaint: elapsedSeconds);

  final ValueListenable<double> elapsedSeconds;
  final bool animated;

  double get currentSeconds => elapsedSeconds.value;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = elapsedSeconds.value;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final bounds = Rect.fromCircle(center: center, radius: radius);

    // 1. 雷达圆盘柔光底面 + 薄荷青细环
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            TwitchDiscoveryColors.supportMint.withValues(alpha: 0.16),
            TwitchDiscoveryColors.cardBg.withValues(alpha: 0.78),
          ],
          stops: const [0.0, 0.76],
        ).createShader(bounds),
    );
    canvas.drawCircle(
      center,
      radius - 0.6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = TwitchDiscoveryColors.supportMint.withValues(alpha: 0.36),
    );

    // 2. 极轻十字准星刻度线
    final crossPaint = Paint()
      ..color = TwitchDiscoveryColors.supportMint.withValues(alpha: 0.14)
      ..strokeWidth = 0.7;
    canvas.drawLine(
      Offset(center.dx - radius * 0.78, center.dy),
      Offset(center.dx + radius * 0.78, center.dy),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius * 0.78),
      Offset(center.dx, center.dy + radius * 0.78),
      crossPaint,
    );

    // 3. 内圈紫韵虚线轨道
    final innerRadius = radius * 0.54;
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = TwitchDiscoveryColors.violetText.withValues(alpha: 0.42);
    const segments = 12;
    const sweepStep = (2 * math.pi) / segments;
    for (var i = 0; i < segments; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: innerRadius),
        i * sweepStep,
        sweepStep * 0.52,
        false,
        dashPaint,
      );
    }

    // 4. 旋转扫描扇区（周期 2.2s）
    final sweepAngle = animated ? (t % 2.2) / 2.2 * 2 * math.pi : -math.pi / 4;
    canvas.save();
    canvas.clipPath(Path()..addOval(bounds));
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = SweepGradient(
          transform: GradientRotation(sweepAngle),
          colors: [
            Colors.transparent,
            Colors.transparent,
            TwitchDiscoveryColors.supportMint.withValues(alpha: 0.22),
            OriginColors.signal.withValues(alpha: 0.58),
            Colors.transparent,
          ],
          stops: const [0.0, 0.70, 0.84, 0.985, 1.0],
        ).createShader(bounds),
    );

    // 扫描前缘高亮指针
    final needleAngle = sweepAngle - 0.04;
    final needleEnd = Offset(
      center.dx + math.cos(needleAngle) * (radius - 1.5),
      center.dy + math.sin(needleAngle) * (radius - 1.5),
    );
    canvas.drawLine(
      center,
      needleEnd,
      Paint()
        ..color = OriginColors.signal.withValues(alpha: 0.82)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // 5. 同心扩散脉冲波纹（周期 2.0s）
    if (animated) {
      final pingT = Curves.easeOut.transform((t % 2.0) / 2.0);
      final pingRadius = radius * (0.28 + 0.68 * pingT);
      final pingAlpha = (1.0 - pingT) * 0.82;
      if (pingAlpha > 0.02) {
        canvas.drawCircle(
          center,
          pingRadius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = OriginColors.signal.withValues(alpha: pingAlpha),
        );
      }
    }

    // 6. 中心信标发光核心
    canvas.drawCircle(
      center,
      6.0,
      Paint()
        ..color = OriginColors.signal.withValues(alpha: 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(
      center,
      3.4,
      Paint()..color = OriginColors.signal,
    );
  }

  @override
  bool shouldRepaint(covariant OrderMatchingRadarPainter oldDelegate) =>
      oldDelegate.elapsedSeconds != elapsedSeconds ||
      oldDelegate.animated != animated;
}

/// 底部「正在进行中」流光能量进度轨道绘制器。
class OrderMatchingEnergyTrackPainter extends CustomPainter {
  OrderMatchingEnergyTrackPainter({
    required this.elapsedSeconds,
    required this.animated,
  }) : super(repaint: elapsedSeconds);

  final ValueListenable<double> elapsedSeconds;
  final bool animated;

  double get currentSeconds => elapsedSeconds.value;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final trackRRect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.height / 2),
    );

    canvas.drawRRect(
      trackRRect,
      Paint()..color = Colors.white.withValues(alpha: 0.09),
    );

    final p = animated
        ? Curves.easeInOut.transform((elapsedSeconds.value % 1.95) / 1.95)
        : 0.42;
    final runnerWidth = size.width * 0.42;
    final left = -runnerWidth * 1.05 + (size.width + runnerWidth * 1.15) * p;
    final runnerRect = Rect.fromLTWH(left, 0, runnerWidth, size.height);

    canvas.save();
    canvas.clipRRect(trackRRect);

    // 发光流光尾迹
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        runnerRect,
        Radius.circular(size.height / 2),
      ),
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Colors.transparent,
            TwitchDiscoveryColors.violet,
            TwitchDiscoveryColors.supportMint,
            OriginColors.signal,
            Colors.white,
          ],
          stops: [0.0, 0.20, 0.62, 0.90, 1.0],
        ).createShader(runnerRect),
    );

    // 头部柔和光晕
    final tipCenter = Offset(left + runnerWidth * 0.92, size.height / 2);
    canvas.drawCircle(
      tipCenter,
      size.height * 2.0,
      Paint()
        ..color = OriginColors.signal.withValues(alpha: 0.48)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant OrderMatchingEnergyTrackPainter oldDelegate) =>
      oldDelegate.elapsedSeconds != elapsedSeconds ||
      oldDelegate.animated != animated;
}

/// 呼吸脉冲信号圆点绘制器（用于状态胶囊、陪玩行与时间线当前节点）。
class OrderMatchingPulsePainter extends CustomPainter {
  OrderMatchingPulsePainter({
    required this.elapsedSeconds,
    required this.animated,
    required this.color,
    this.coreRadius = 3.0,
    this.ringOnly = false,
    this.periodSeconds = 1.8,
  }) : super(repaint: elapsedSeconds);

  final ValueListenable<double> elapsedSeconds;
  final bool animated;
  final Color color;
  final double coreRadius;
  final bool ringOnly;
  final double periodSeconds;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) / 2;

    if (animated) {
      final raw = (elapsedSeconds.value % periodSeconds) / periodSeconds;
      if (raw < 0.82) {
        final u = Curves.easeOut.transform(raw / 0.82);
        final ringRadius = coreRadius + (maxR - coreRadius) * u;
        final alpha = (1.0 - u) * 0.78;
        canvas.drawCircle(
          center,
          ringRadius,
          Paint()
            ..style = ringOnly ? PaintingStyle.stroke : PaintingStyle.fill
            ..strokeWidth = 1.5
            ..color = color.withValues(alpha: alpha),
        );
      }
    } else if (!ringOnly) {
      canvas.drawCircle(
        center,
        coreRadius * 1.7,
        Paint()..color = color.withValues(alpha: 0.22),
      );
    }

    if (!ringOnly) {
      canvas.drawCircle(
        center,
        coreRadius * 1.45,
        Paint()
          ..color = color.withValues(alpha: 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(center, coreRadius, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant OrderMatchingPulsePainter oldDelegate) =>
      oldDelegate.elapsedSeconds != elapsedSeconds ||
      oldDelegate.animated != animated ||
      oldDelegate.color != color ||
      oldDelegate.coreRadius != coreRadius ||
      oldDelegate.ringOnly != ringOnly ||
      oldDelegate.periodSeconds != periodSeconds;
}
