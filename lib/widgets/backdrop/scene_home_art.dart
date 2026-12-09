import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';
import 'game_vector_primitives.dart';

/// 首页双屏背景入口：
/// - 精选大厅（`morph = 0.0`）：保持原有 SpaceXSI 风格 3D 黑洞事件视界与点阵波浪网格方案；
/// - 心愿匹配（`morph = 1.0`）：采用「星愿环幕 × 焦点圣光」流动光影方案，随心愿主题切色、
///   随 3D 人像卡轮播公转并在切换心愿/重新匹配时柔光呼吸；
/// - 双屏拖拽与切屏过渡期间（`0.0 < morph < 1.0`）：在两套方案之间平滑溶合过渡。
void drawHomeScene(Canvas canvas, Size size, GameBackdropMotion motion) {
  if (size.isEmpty) return;

  final morph = motion.effectiveHomeMorph.clamp(0.0, 1.0);
  if (morph <= 0.001) {
    _drawFeaturedHallOriginalScene(canvas, size, motion);
    return;
  }

  if (morph >= 0.999) {
    _drawWishMatchAuroraScene(canvas, size, motion, morph: 1.0);
    return;
  }

  // 双屏过渡期：底层保留精选大厅原方案，上层平滑溶入心愿匹配流光舞台。
  _drawFeaturedHallOriginalScene(canvas, size, motion);
  final wishAlpha = Curves.easeInOutCubic.transform(morph).clamp(0.0, 1.0);
  final rect = Offset.zero & size;
  canvas.saveLayer(
    rect,
    Paint()..color = Color.fromRGBO(255, 255, 255, wishAlpha),
  );
  _drawWishMatchAuroraScene(canvas, size, motion, morph: morph);
  canvas.restore();
}

/// 精选大厅原版背景：3D 黑洞事件视界与相对论点阵波浪网格。
void _drawFeaturedHallOriginalScene(
  Canvas canvas,
  Size size,
  GameBackdropMotion motion,
) {
  const cosmicBlue = Color(0xFF4282FF);
  const horizonCrimson = Color(0xFFC43D5F);
  const deepIndigo = Color(0xFF5468E0);

  final shift = motion.parallaxShift(maxY: 16, maxX: 12, gyroWeight: 10);
  final phase = motion.phaseProgress.clamp(0.0, 1.0);
  final scale = (size.shortestSide / 390.0).clamp(0.80, 1.28);

  // 1. Deep obsidian space base with whisper-soft horizon tint.
  drawVoidAtmosphere(
    canvas,
    size,
    primaryTint: cosmicBlue,
    secondaryTint: horizonCrimson,
    primaryAnchor: Offset(0.76 - phase * 0.10, 0.24 + phase * 0.04),
    secondaryAnchor: Offset(0.18 + phase * 0.08, 0.80),
    shift: shift,
    glowStrength: 0.95,
  );

  // 2. Distant upper-left counter-horizon filament for atmospheric depth.
  drawPerspectiveDotWaveMesh(
    canvas,
    size,
    motion: motion,
    ridgeColor: deepIndigo,
    troughColor: cosmicBlue,
    startFrac: const Offset(-0.20, 0.30),
    endFrac: const Offset(0.98, 0.07),
    archHeightFrac: 0.08,
    depthSpreadFrac: 0.16,
    cols: 28,
    rows: 8,
    meshAlpha: 0.048,
    dotAlpha: 0.18,
    dotBaseSize: 1.28,
    waveFrequency: 4.2,
    waveAmplitude: 5.5,
    phaseOffset: 1.4,
    ridgeGlowAlpha: 0.025,
    denseSubDots: false,
  );

  // 3. Sculptural Black-Hole Event Horizon & Accretion Dot-Matrix Funnel.
  final blackHoleCenter =
      Offset(
        size.width * (0.78 - phase * 0.14),
        size.height * (0.27 + phase * 0.07),
      ) +
      shift * 0.72;
  final blackHoleRadius = 188.0 * scale;

  drawBlackHoleMatrix(
    canvas,
    size,
    center: blackHoleCenter,
    outerRadius: blackHoleRadius,
    motion: motion,
    rimColor: cosmicBlue,
    accretionColor: horizonCrimson,
    rings: 11,
    spokes: 42,
    tiltAngle: -0.32 + phase * 0.14,
    squashY: 0.40,
    meshAlpha: 0.095,
    dotAlpha: 0.38,
  );

  // 4. Primary SpaceXSI-style sweeping curved dot-matrix & wireframe wave arc.
  drawPerspectiveDotWaveMesh(
    canvas,
    size,
    motion: motion,
    ridgeColor: cosmicBlue,
    troughColor: horizonCrimson,
    startFrac: Offset(-0.20, 0.84 - phase * 0.04),
    endFrac: Offset(1.20, 0.40 + phase * 0.05),
    archHeightFrac: 0.20,
    depthSpreadFrac: 0.36,
    cols: 44,
    rows: 16,
    meshAlpha: 0.105,
    dotAlpha: 0.44,
    dotBaseSize: 1.65,
    waveFrequency: 5.4,
    waveAmplitude: 10.2,
    phaseOffset: phase * 0.75,
    ridgeGlowAlpha: 0.075,
    gravityCenter: blackHoleCenter,
    gravityRadius: blackHoleRadius * 0.78,
    gravityPull: 24.0 * scale,
    denseSubDots: true,
  );

  // 5. Gentle reading attenuation veil & whisper touch ripple.
  drawSoftReadingMask(canvas, size, centerAlpha: 0.22, edgeAlpha: 0.24);
  drawSubtlePointerRipple(
    canvas,
    size,
    pointerNorm: motion.pointerNormalized,
    impulse: motion.impulse,
    phase: motion.impulsePhase,
    color: cosmicBlue,
  );
}

const double _tau = math.pi * 2.0;

/// 心愿匹配流动光影场景：「星愿环幕 × 焦点圣光」环绕式动态主题极光。
void _drawWishMatchAuroraScene(
  Canvas canvas,
  Size size,
  GameBackdropMotion motion, {
  required double morph,
}) {
  final rect = Offset.zero & size;
  final w = size.width;
  final h = size.height;
  final shortSide = math.min(w, h);
  final theta = motion.ambientPhase * _tau;
  final gyroShift = motion.parallaxShift(
    maxY: 16,
    maxX: 14,
    pointerWeight: 6,
    gyroWeight: 12,
  );
  final waveKick = motion.waveEnergy * 0.28 + motion.impulse * 0.22;
  final drift = motion.carouselDrift;
  final wishPrimary = motion.wishPrimaryColor;
  final wishSecondary = motion.wishSecondaryColor;
  final wishBloom = motion.wishBloom;

  canvas.save();
  canvas.clipRect(rect);

  // 1. 深邃丝绒黑曜石底色（微幅融入心愿副色调，保持高质感暗场）
  final breath = (math.sin(theta) + 1.0) * 0.5;
  final topColor =
      Color.lerp(
        const Color(0xFF090712),
        Color.lerp(wishSecondary, wishPrimary, 0.35)!,
        0.13 + breath * 0.04,
      ) ??
      const Color(0xFF0B0714);
  final midColor =
      Color.lerp(const Color(0xFF060811), wishSecondary, 0.06) ??
      const Color(0xFF060811);

  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, midColor, const Color(0xFF05080D)],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(rect),
  );

  // 根据当前心愿主副色自动派生第三谐波珠光高光色，赋予每套心愿主题三色液态层次
  final hslPrimary = HSLColor.fromColor(wishPrimary);
  final iridescentCrest = hslPrimary
      .withHue((hslPrimary.hue + 24.0) % 360.0)
      .withSaturation((hslPrimary.saturation * 0.92).clamp(0.45, 0.95))
      .withLightness((hslPrimary.lightness + 0.14).clamp(0.58, 0.82))
      .toColor();

  final riseOffset = (1.0 - morph) * h * 0.16;
  final stageCenter = Offset(
    w * 0.50 + gyroShift.dx * 0.55 + drift * 18.0,
    h * 0.46 + gyroShift.dy * 0.45 + riseOffset,
  );
  final orbitAngle = theta + drift * 0.65;
  final bloomBoost = 1.0 + wishBloom * 0.34 + waveKick * 0.18;

  // 2. 焦点人像背后的椭圆呼吸圣光晕
  final haloBreath = (math.sin(theta * 2.0 - 0.4) + 1.0) * 0.5;
  _drawGaussianPlume(
    canvas: canvas,
    center: stageCenter,
    radius: shortSide * (0.58 + 0.05 * haloBreath + wishBloom * 0.12),
    scaleX: 1.02,
    scaleY: 1.38,
    rotation: 0.08 * math.sin(orbitAngle),
    color: Color.lerp(wishPrimary, iridescentCrest, 0.32)!,
    opacity: 0.28 + wishBloom * 0.14,
    blendMode: BlendMode.screen,
  );

  // 3. 环绕焦点舞台公转的三组星愿极光云（随 3D 卡片轮播同步偏转）
  final orbitRx = shortSide * 0.36;
  final orbitRy = h * 0.21;

  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      stageCenter.dx + math.cos(orbitAngle - 0.5) * orbitRx,
      stageCenter.dy + math.sin(orbitAngle - 0.5) * orbitRy - h * 0.06,
    ),
    radius: shortSide * (0.66 + 0.06 * math.sin(2 * theta)),
    scaleX: 1.42,
    scaleY: 0.92,
    rotation: orbitAngle * 0.35,
    color: wishPrimary,
    opacity: 0.34 * bloomBoost,
    blendMode: BlendMode.screen,
  );

  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      stageCenter.dx + math.cos(orbitAngle + 1.65) * orbitRx * 1.06,
      stageCenter.dy + math.sin(orbitAngle + 1.65) * orbitRy * 1.08,
    ),
    radius: shortSide * (0.72 + 0.06 * math.cos(2 * theta)),
    scaleX: 1.36,
    scaleY: 1.04,
    rotation: -orbitAngle * 0.30,
    color: wishSecondary,
    opacity: 0.36 * bloomBoost,
    blendMode: BlendMode.screen,
  );

  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      stageCenter.dx + math.cos(orbitAngle + 3.75) * orbitRx * 0.92,
      stageCenter.dy + math.sin(orbitAngle + 3.75) * orbitRy * 0.95 + h * 0.05,
    ),
    radius: shortSide * 0.56,
    scaleX: 1.50,
    scaleY: 0.76,
    rotation: 0.42 * math.sin(theta),
    color: iridescentCrest,
    opacity: 0.24 * bloomBoost,
    blendMode: BlendMode.screen,
  );

  // 4. 上环抱星愿弧幕（柔拱形星环掠过心愿胶囊与人像卡顶缘）
  _drawArchedWishCurtain(
    canvas: canvas,
    size: size,
    yBase: h * 0.22 + riseOffset * 0.7,
    archLift: -h * (0.085 + 0.014 * math.sin(theta)),
    amplitude: h * 0.022,
    outerThickness: shortSide * 0.22,
    coreThickness: shortSide * 0.056,
    theta: theta + drift * 0.75,
    phaseShift: 0.4,
    outerBlur: 38,
    coreBlur: 17,
    outerColors: [
      wishSecondary.withValues(alpha: 0.0),
      wishSecondary.withValues(alpha: 0.28 * bloomBoost),
      wishPrimary.withValues(alpha: 0.30 * bloomBoost),
      iridescentCrest.withValues(alpha: 0.26 * bloomBoost),
      wishSecondary.withValues(alpha: 0.24 * bloomBoost),
      wishPrimary.withValues(alpha: 0.0),
    ],
    coreColors: [
      Colors.transparent,
      wishPrimary.withValues(alpha: 0.22 * bloomBoost),
      iridescentCrest.withValues(alpha: 0.30 * bloomBoost),
      wishSecondary.withValues(alpha: 0.20 * bloomBoost),
      Colors.transparent,
      Colors.transparent,
    ],
  );

  // 5. 下承托星愿底座弧幕（轻柔托举 3D 卡片底部与「重新匹配」按钮）
  _drawArchedWishCurtain(
    canvas: canvas,
    size: size,
    yBase: h * 0.75 + riseOffset * 0.9,
    archLift: h * (0.075 + 0.014 * math.cos(theta)),
    amplitude: h * 0.020,
    outerThickness: shortSide * 0.23,
    coreThickness: shortSide * 0.052,
    theta: -theta + drift * 0.85,
    phaseShift: 2.4,
    outerBlur: 36,
    coreBlur: 16,
    outerColors: [
      wishPrimary.withValues(alpha: 0.0),
      wishPrimary.withValues(alpha: 0.26 * bloomBoost),
      iridescentCrest.withValues(alpha: 0.28 * bloomBoost),
      wishSecondary.withValues(alpha: 0.30 * bloomBoost),
      wishPrimary.withValues(alpha: 0.18 * bloomBoost),
      wishSecondary.withValues(alpha: 0.0),
    ],
    coreColors: [
      Colors.transparent,
      wishPrimary.withValues(alpha: 0.18 * bloomBoost),
      iridescentCrest.withValues(alpha: 0.28 * bloomBoost),
      wishSecondary.withValues(alpha: 0.22 * bloomBoost),
      Colors.transparent,
      Colors.transparent,
    ],
  );

  // 6. 「重新匹配」按钮下方星愿光池
  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      w * (0.50 + 0.14 * math.sin(theta + 1.3)) + drift * 12.0,
      h * 0.83 + riseOffset * 0.8,
    ),
    radius: shortSide * (0.54 + wishBloom * 0.10),
    scaleX: 1.72,
    scaleY: 0.42,
    rotation: 0.0,
    color: Color.lerp(iridescentCrest, wishPrimary, 0.5)!,
    opacity: 0.24 + wishBloom * 0.14,
    blendMode: BlendMode.screen,
  );

  // 7. 两侧柔和边缘星愿折射弧
  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      -shortSide * 0.07,
      h * (0.38 + 0.16 * math.sin(theta - 0.6)),
    ),
    radius: shortSide * 0.38,
    scaleX: 0.42,
    scaleY: 1.85,
    rotation: 0.0,
    color: wishPrimary,
    opacity: 0.24 * bloomBoost,
    blendMode: BlendMode.screen,
  );
  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      w + shortSide * 0.07,
      h * (0.56 - 0.16 * math.cos(theta + 0.4)),
    ),
    radius: shortSide * 0.38,
    scaleX: 0.42,
    scaleY: 1.85,
    rotation: 0.0,
    color: wishSecondary,
    opacity: 0.26 * bloomBoost,
    blendMode: BlendMode.screen,
  );

  // 8. 暗影层次护目幕与轻触微光涟漪
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF05080E).withValues(alpha: 0.26),
          Colors.transparent,
          const Color(0xFF05080E).withValues(alpha: 0.12),
          const Color(0xFF05080E).withValues(alpha: 0.24),
        ],
        stops: const [0.0, 0.18, 0.66, 1.0],
      ).createShader(rect),
  );

  final shadowCenter = Offset(
    w * (0.50 - 0.24 * math.cos(theta + 0.9)),
    h * 0.64,
  );
  final shadowRadius = math.max(w, h) * 0.42;
  canvas.drawCircle(
    shadowCenter,
    shadowRadius,
    Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF04070D).withValues(alpha: 0.26),
          const Color(0xFF04070D).withValues(alpha: 0.09),
          Colors.transparent,
        ],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(
        Rect.fromCircle(center: shadowCenter, radius: shadowRadius),
      ),
  );

  final pointer = motion.pointerNormalized;
  final impulse = motion.impulse;
  if (pointer != null && impulse > 0.01) {
    final center = Offset(
      w * (0.5 + pointer.dx * 0.5),
      h * (0.5 + pointer.dy * 0.5),
    );
    final radius = shortSide * (0.16 + motion.impulsePhase * 0.26);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = RadialGradient(
          colors: [
            wishPrimary.withValues(alpha: 0.14 * impulse),
            wishPrimary.withValues(alpha: 0.04 * impulse),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  canvas.restore();
}

void _drawGaussianPlume({
  required Canvas canvas,
  required Offset center,
  required double radius,
  required double scaleX,
  required double scaleY,
  required double rotation,
  required Color color,
  required double opacity,
  required BlendMode blendMode,
}) {
  final alpha = opacity.clamp(0.0, 1.0);
  if (alpha <= 0.002 || radius <= 1.0) return;

  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(rotation);
  canvas.scale(scaleX, scaleY);

  final bounds = Rect.fromCircle(center: Offset.zero, radius: radius);
  final paint = Paint()
    ..blendMode = blendMode
    ..shader = RadialGradient(
      colors: [
        color.withValues(alpha: alpha),
        color.withValues(alpha: alpha * 0.64),
        color.withValues(alpha: alpha * 0.25),
        color.withValues(alpha: alpha * 0.06),
        color.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.26, 0.54, 0.80, 1.0],
    ).createShader(bounds);

  canvas.drawCircle(Offset.zero, radius, paint);
  canvas.restore();
}

void _drawArchedWishCurtain({
  required Canvas canvas,
  required Size size,
  required double yBase,
  required double archLift,
  required double amplitude,
  required double outerThickness,
  required double coreThickness,
  required double theta,
  required double phaseShift,
  required double outerBlur,
  required double coreBlur,
  required List<Color> outerColors,
  required List<Color> coreColors,
}) {
  const stops = [0.0, 0.18, 0.42, 0.66, 0.86, 1.0];
  final w = size.width;
  final outerPath = _buildArchedBandPath(
    width: w,
    yBase: yBase,
    amplitude: amplitude,
    thickness: outerThickness,
    theta: theta,
    phaseShift: phaseShift,
    archLift: archLift,
    crestOffset: 0.0,
  );

  final gradShift = math.sin(theta + phaseShift) * 0.22;
  final shaderRect = Rect.fromLTWH(
    0,
    yBase - outerThickness * 1.8 - archLift.abs(),
    w,
    outerThickness * 3.6 + archLift.abs() * 2.0,
  );

  canvas.drawPath(
    outerPath,
    Paint()
      ..blendMode = BlendMode.screen
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, outerBlur)
      ..shader = LinearGradient(
        begin: Alignment(-1.0 + gradShift, -0.12),
        end: Alignment(1.0 + gradShift, 0.12),
        colors: outerColors,
        stops: stops,
      ).createShader(shaderRect),
  );

  final corePath = _buildArchedBandPath(
    width: w,
    yBase: yBase,
    amplitude: amplitude * 1.05,
    thickness: coreThickness,
    theta: theta,
    phaseShift: phaseShift + 0.16,
    archLift: archLift * 1.05,
    crestOffset: archLift < 0 ? -outerThickness * 0.10 : outerThickness * 0.10,
  );

  canvas.drawPath(
    corePath,
    Paint()
      ..blendMode = BlendMode.plus
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, coreBlur)
      ..shader = LinearGradient(
        begin: Alignment(-1.0 + gradShift * 1.15, -0.08),
        end: Alignment(1.0 + gradShift * 1.15, 0.08),
        colors: coreColors,
        stops: stops,
      ).createShader(shaderRect),
  );
}

Path _buildArchedBandPath({
  required double width,
  required double yBase,
  required double amplitude,
  required double thickness,
  required double theta,
  required double phaseShift,
  required double archLift,
  required double crestOffset,
}) {
  const segments = 24;
  final startX = -width * 0.16;
  final endX = width * 1.16;
  final spanX = endX - startX;

  final topPoints = <Offset>[];
  final bottomPoints = <Offset>[];

  for (var i = 0; i <= segments; i++) {
    final u = i / segments;
    final x = startX + spanX * u;
    final arch = archLift * math.sin(u * math.pi);
    final w1 = math.sin(u * _tau + theta + phaseShift);
    final w2 = 0.42 * math.sin(u * _tau * 1.7 - theta + phaseShift * 1.4);
    final centerY = yBase + arch + crestOffset + amplitude * (w1 + w2);

    final envelope = 0.34 + 0.66 * math.sin(u * math.pi);
    final fold = 0.76 + 0.30 * math.cos(u * _tau * 1.2 + theta + phaseShift);
    final halfH = thickness * 0.5 * envelope * fold;

    topPoints.add(Offset(x, centerY - halfH));
    bottomPoints.add(Offset(x, centerY + halfH));
  }

  final path = Path()..moveTo(topPoints.first.dx, topPoints.first.dy);
  for (var i = 0; i < topPoints.length - 1; i++) {
    final p0 = topPoints[i];
    final p1 = topPoints[i + 1];
    final mid = Offset((p0.dx + p1.dx) * 0.5, (p0.dy + p1.dy) * 0.5);
    path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
  }
  path.lineTo(topPoints.last.dx, topPoints.last.dy);
  path.lineTo(bottomPoints.last.dx, bottomPoints.last.dy);
  for (var i = bottomPoints.length - 1; i > 0; i--) {
    final p0 = bottomPoints[i];
    final p1 = bottomPoints[i - 1];
    final mid = Offset((p0.dx + p1.dx) * 0.5, (p0.dy + p1.dy) * 0.5);
    path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
  }
  path.close();
  return path;
}
