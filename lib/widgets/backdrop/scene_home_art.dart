import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';

const double _tau = math.pi * 2.0;
const Color _hallBaseColor = Color(0xFFF2F2F7);

/// 首页双屏背景入口：
/// - 精选大厅（`morph = 0.0`）：保持 Apple HIG 扁平系统分组灰底（`#F2F2F7`）；
/// - 心愿匹配（`morph = 1.0`）：在纯白焦点卡背后呈现亮色朦胧「Gemini 棱镜极光 + 匹配共鸣」流光，
///   随心愿主题切换柔和色温、随 3D 轮播环绕偏转，并在切词或「重新匹配」时聚拢绽放；
/// - 双屏切换与拖拽期间（`0.0 < morph < 1.0`）：在纯平灰底与朦胧流光之间无缝溶合。
void drawHomeScene(Canvas canvas, Size size, GameBackdropMotion motion) {
  if (size.isEmpty) return;

  final rect = Offset.zero & size;
  // 精选大厅始终维持纯平中性系统灰底，避免切屏瞬间出现背景跳变。
  canvas.drawRect(rect, Paint()..color = _hallBaseColor);

  final morph = motion.effectiveHomeMorph.clamp(0.0, 1.0);
  if (morph <= 0.001) return;

  if (morph >= 0.999) {
    _drawWishMatchAuroraScene(canvas, size, motion, morph: 1.0);
    return;
  }

  final wishAlpha = Curves.easeInOutCubic.transform(morph).clamp(0.0, 1.0);
  canvas.saveLayer(
    rect,
    Paint()..color = Color.fromRGBO(255, 255, 255, wishAlpha),
  );
  _drawWishMatchAuroraScene(canvas, size, motion, morph: morph);
  canvas.restore();
}

/// 面向亮色画布调校的朦胧棱镜色板（避免深橄榄/暗青色在浅底上显得发闷发灰）。
class _WishAuroraSpectrum {
  const _WishAuroraSpectrum({
    required this.primary,
    required this.secondary,
    required this.geminiSky,
    required this.geminiIris,
    required this.blushHint,
    required this.pearlCore,
  });

  final Color primary;
  final Color secondary;
  final Color geminiSky;
  final Color geminiIris;
  final Color blushHint;
  final Color pearlCore;

  static _WishAuroraSpectrum fromTheme(Color rawPrimary, Color rawSecondary) {
    final primary = _luminousPastel(
      rawPrimary,
      minS: 0.78,
      maxS: 0.92,
      minL: 0.62,
      maxL: 0.70,
    );
    final secondary = _luminousPastel(
      rawSecondary,
      minS: 0.74,
      maxS: 0.90,
      minL: 0.56,
      maxL: 0.66,
    );

    final primaryHsl = HSLColor.fromColor(primary);
    final isWarmTheme = primaryHsl.hue < 56.0 || primaryHsl.hue > 300.0;

    // 保留标志性 Gemini 天青 → 鸢尾紫 → 柔雾粉折射光感，同时随心愿主色微调保持和谐。
    final geminiSky = Color.lerp(
      isWarmTheme ? const Color(0xFF7DD3FC) : const Color(0xFF4CA2FF),
      secondary,
      isWarmTheme ? 0.24 : 0.14,
    )!;
    final geminiIris = Color.lerp(
      isWarmTheme ? const Color(0xFFC4B5FD) : const Color(0xFF9F86FF),
      primaryHsl
          .withHue((primaryHsl.hue + (isWarmTheme ? 290.0 : 155.0)) % 360.0)
          .withSaturation(0.80)
          .withLightness(0.72)
          .toColor(),
      0.20,
    )!;
    final blushHint = isWarmTheme
        ? const Color(0xFFFDE08E)
        : const Color(0xFFF3AEE8);
    final pearlCore = Color.lerp(primary, Colors.white, 0.76)!;

    return _WishAuroraSpectrum(
      primary: primary,
      secondary: secondary,
      geminiSky: geminiSky,
      geminiIris: geminiIris,
      blushHint: blushHint,
      pearlCore: pearlCore,
    );
  }

  static Color _luminousPastel(
    Color color, {
    required double minS,
    required double maxS,
    required double minL,
    required double maxL,
  }) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withSaturation(hsl.saturation.clamp(minS, maxS))
        .withLightness(hsl.lightness.clamp(minL, maxL))
        .toColor();
  }
}

/// 心愿匹配「朦胧 Gemini 棱镜流光 × 匹配共鸣」亮色背景绘制。
/// 全程采用多阶高斯曲线渐变（无 `MaskFilter.blur` 全屏卷积），在 iOS/Android/Web 均保持顺滑低开销。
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
  final drift = motion.carouselDrift;
  final bloom = motion.wishBloom.clamp(0.0, 1.0);
  final waveKick =
      (motion.waveEnergy * 0.22 + motion.impulse * 0.14).clamp(0.0, 0.36);
  final shift = motion.parallaxShift(
    maxY: 12,
    maxX: 10,
    pointerWeight: 5,
    gyroWeight: 8,
  );

  final spectrum = _WishAuroraSpectrum.fromTheme(
    motion.wishPrimaryColor,
    motion.wishSecondaryColor,
  );

  // 舞台视觉焦点精准对齐 3D 人像卡中心区域，随切换心愿/拖卡轻微跟随。
  final riseOffset = (1.0 - morph) * h * 0.08;
  final stageCenter = Offset(
    w * 0.50 + shift.dx * 0.45 + drift * 22.0,
    h * 0.455 + shift.dy * 0.35 + riseOffset,
  );

  // 切换心愿或点击「重新匹配」时，流光云团向卡片中心微微聚拢并提高通透亮度。
  final converge = 1.0 - bloom * 0.30;
  final energy = 1.0 + bloom * 0.28 + waveKick * 0.16;
  final orbitAngle = theta + drift * 0.62 + bloom * 0.58;
  final breath = (math.sin(theta) + 1.0) * 0.5;

  canvas.save();
  canvas.clipRect(rect);

  // 1. 轻盈珠光雾底（上下边缘无缝衔接 #F2F2F7，中景微透出清透棱镜珠光）
  final mistMid = Color.lerp(
    const Color(0xFFF3F6FC),
    spectrum.geminiSky,
    0.055 + breath * 0.02 + bloom * 0.025,
  )!;
  final mistLower = Color.lerp(
    const Color(0xFFF3F5FA),
    spectrum.geminiIris,
    0.038 + (1.0 - breath) * 0.015,
  )!;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_hallBaseColor, mistMid, mistLower, _hallBaseColor],
        stops: const [0.0, 0.28, 0.72, 1.0],
      ).createShader(rect),
  );

  // 2. 广域朦胧棱镜云幕（4 组大尺度高斯椭圆缓慢环绕，营造 Gemini App 标志性晕染雾感）
  final cloudRx = shortSide * 0.32 * converge;
  final cloudRy = h * 0.175 * converge;

  // 左上：品牌青柠 → 薄荷柔光云
  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      stageCenter.dx + math.cos(orbitAngle + 2.55) * cloudRx * 1.08,
      stageCenter.dy + math.sin(orbitAngle + 2.55) * cloudRy - h * 0.05,
    ),
    radius: shortSide * (0.90 + 0.06 * math.sin(theta * 2.0)),
    scaleX: 1.24,
    scaleY: 0.98,
    rotation: 0.28 * math.sin(theta),
    color: Color.lerp(spectrum.primary, spectrum.secondary, 0.18)!,
    opacity: 0.36 * energy,
  );

  // 右上：Gemini 晴空天蓝主光云
  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      stageCenter.dx + math.cos(orbitAngle - 0.50) * cloudRx * 1.15,
      stageCenter.dy + math.sin(orbitAngle - 0.50) * cloudRy - h * 0.06,
    ),
    radius: shortSide * (0.94 + 0.07 * math.cos(theta * 2.0 - 0.4)),
    scaleX: 1.28,
    scaleY: 1.02,
    rotation: -0.32 * math.cos(theta),
    color: spectrum.geminiSky,
    opacity: 0.40 * energy,
  );

  // 右下：鸢尾淡紫棱镜雾云（赋予经典的 Gemini 幻彩层次）
  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      stageCenter.dx + math.cos(orbitAngle + 0.95) * cloudRx * 1.08,
      stageCenter.dy + math.sin(orbitAngle + 0.95) * cloudRy + h * 0.08,
    ),
    radius: shortSide * (0.86 + 0.06 * math.sin(theta * 2.0 + 1.1)),
    scaleX: 1.32,
    scaleY: 0.94,
    rotation: 0.22 + 0.25 * math.cos(theta),
    color: spectrum.geminiIris,
    opacity: 0.35 * energy,
  );

  // 左下：清透薄荷青 / 柔雾粉折射辅云
  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      stageCenter.dx + math.cos(orbitAngle + 4.10) * cloudRx * 1.00,
      stageCenter.dy + math.sin(orbitAngle + 4.10) * cloudRy + h * 0.09,
    ),
    radius: shortSide * (0.80 + 0.05 * math.cos(theta * 2.0 + 0.7)),
    scaleX: 1.36,
    scaleY: 0.86,
    rotation: -0.20 + 0.20 * math.sin(theta),
    color: Color.lerp(
      spectrum.secondary,
      spectrum.blushHint,
      0.38 + 0.20 * ((math.sin(theta + 0.8) + 1.0) * 0.5),
    )!,
    opacity: 0.30 * energy,
  );

  // 3. 双道环抱式朦胧流光丝带（无硬边柔雾光簇沿弧线滑动，连接心愿栏、焦点卡与底部按钮）
  _drawHazyFlowRibbon(
    canvas: canvas,
    size: size,
    yBase: h * 0.255 + riseOffset * 0.65,
    archLift: -h * (0.050 + 0.014 * math.sin(theta)),
    amplitude: h * (0.022 + bloom * 0.010),
    puffRadius: shortSide * (0.34 + bloom * 0.04),
    stretchX: 1.50,
    stretchY: 0.60,
    theta: theta + drift * 0.58,
    phaseShift: 0.2,
    colors: [
      spectrum.primary,
      spectrum.secondary,
      spectrum.geminiSky,
      spectrum.geminiIris,
    ],
    opacity: (0.155 + bloom * 0.055) * (0.94 + 0.06 * breath),
  );

  _drawHazyFlowRibbon(
    canvas: canvas,
    size: size,
    yBase: h * 0.665 + riseOffset * 0.85,
    archLift: h * (0.048 + 0.012 * math.cos(theta + 0.4)),
    amplitude: h * (0.020 + bloom * 0.010),
    puffRadius: shortSide * (0.34 + bloom * 0.04),
    stretchX: 1.52,
    stretchY: 0.58,
    theta: -theta + drift * 0.68,
    phaseShift: 2.3,
    colors: [
      spectrum.blushHint,
      spectrum.geminiIris,
      spectrum.geminiSky,
      spectrum.primary,
    ],
    opacity: (0.145 + bloom * 0.055) * (0.92 + 0.08 * (1.0 - breath)),
  );

  // 4. 双层错位旋转棱镜光雾环（宽肩高斯羽化，彻底消除硬边圆环感）
  final haloScaleA = 1.0 + 0.042 * math.sin(theta * 2.0 - 0.5) - bloom * 0.05;
  _drawOrganicHaloVeil(
    canvas: canvas,
    center: stageCenter,
    radiusX: shortSide * 0.56 * haloScaleA,
    radiusY: h * 0.305 * haloScaleA,
    tiltAngle: 0.14 * math.sin(theta),
    rotationAngle: theta + drift * 0.82 + bloom * 1.10,
    colors: [
      spectrum.primary,
      spectrum.secondary,
      spectrum.geminiSky,
      spectrum.geminiIris,
      spectrum.blushHint,
      spectrum.primary,
    ],
    opacity: (0.34 + bloom * 0.18).clamp(0.0, 0.58),
  );

  final haloScaleB = 0.96 + 0.045 * math.cos(theta * 2.0 + 0.6) - bloom * 0.04;
  _drawOrganicHaloVeil(
    canvas: canvas,
    center: stageCenter + Offset(math.sin(theta) * 8.0, math.cos(theta) * 6.0),
    radiusX: shortSide * 0.50 * haloScaleB,
    radiusY: h * 0.27 * haloScaleB,
    tiltAngle: -0.16 * math.cos(theta),
    rotationAngle: -theta * 0.85 + 1.8 - drift * 0.45,
    colors: [
      spectrum.geminiSky,
      spectrum.geminiIris,
      spectrum.blushHint,
      spectrum.primary,
      spectrum.secondary,
      spectrum.geminiSky,
    ],
    opacity: (0.24 + bloom * 0.14).clamp(0.0, 0.44),
  );

  // 5. 两条反向公转的「寻光轨迹」光斑（沿焦点卡外围流动汇聚，直观传达匹配感应感）
  final orbRx = shortSide * 0.345 * converge;
  final orbRy = h * 0.205 * converge;
  _drawOrbitalFlowCrest(
    canvas: canvas,
    center: stageCenter,
    rx: orbRx,
    ry: orbRy,
    angle: orbitAngle * 1.15 - 0.75,
    radius: shortSide * (0.42 + bloom * 0.08),
    color: Color.lerp(spectrum.geminiSky, spectrum.geminiIris, 0.32)!,
    opacity: (0.36 + bloom * 0.18).clamp(0.0, 0.60),
  );
  _drawOrbitalFlowCrest(
    canvas: canvas,
    center: stageCenter,
    rx: orbRx * 1.02,
    ry: orbRy * 0.98,
    angle: orbitAngle * 1.15 + math.pi - 0.55,
    radius: shortSide * (0.40 + bloom * 0.08),
    color: Color.lerp(spectrum.primary, spectrum.secondary, 0.35)!,
    opacity: (0.34 + bloom * 0.18).clamp(0.0, 0.56),
  );

  // 6. 缓慢扩散的朦胧「契合共鸣波纹」（两道交错脉冲，强化正在匹配/共振的体感）
  for (var i = 0; i < 2; i++) {
    final cycle = (motion.ambientPhase * 2.0 + i * 0.5) % 1.0;
    final eased = Curves.easeOutCubic.transform(cycle);
    final envelope = math.sin(cycle * math.pi) * (1.0 - cycle * 0.32);
    if (envelope <= 0.01) continue;
    final rippleColor = Color.lerp(
      i == 0 ? spectrum.geminiSky : spectrum.primary,
      spectrum.geminiIris,
      eased * 0.50,
    )!;
    _drawSoftResonanceRipple(
      canvas: canvas,
      center: stageCenter,
      radiusX: shortSide * (0.42 + eased * 0.58),
      radiusY: h * (0.22 + eased * 0.29),
      color: rippleColor,
      opacity: envelope * (0.22 + bloom * 0.09),
    );
  }

  // 切换心愿或重新匹配时，额外释放一道更通透的匹配光浪
  if (bloom > 0.01) {
    final bloomProgress = 1.0 - bloom;
    _drawSoftResonanceRipple(
      canvas: canvas,
      center: stageCenter,
      radiusX: shortSide * (0.42 + bloomProgress * 0.64),
      radiusY: h * (0.22 + bloomProgress * 0.31),
      color: Color.lerp(spectrum.primary, spectrum.geminiSky, 0.42)!,
      opacity: bloom * 0.30,
    );
  }

  // 7. 焦点卡核心柔白珠光垫层（轻轻托起纯白卡片轮廓，保持前后景通透）
  _drawGaussianPlume(
    canvas: canvas,
    center: stageCenter,
    radius: shortSide * (0.58 + 0.04 * breath + bloom * 0.14),
    scaleX: 0.96,
    scaleY: 1.28,
    rotation: 0.05 * math.sin(theta),
    color: Color.lerp(spectrum.pearlCore, Colors.white, 0.42)!,
    opacity: (0.44 + bloom * 0.20).clamp(0.0, 0.70),
  );

  // 8. 底部「重新匹配」按钮下方柔和呼吸光池，让主操作与上方卡片遥相呼应
  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      w * (0.50 + 0.12 * math.sin(theta + 1.1)) + drift * 12.0,
      h * 0.840 + riseOffset * 0.6,
    ),
    radius: shortSide * (0.56 + bloom * 0.10),
    scaleX: 1.56,
    scaleY: 0.46,
    rotation: 0.0,
    color: Color.lerp(spectrum.primary, spectrum.secondary, 0.32)!,
    opacity: (0.28 + bloom * 0.16).clamp(0.0, 0.48),
  );
  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(
      w * (0.50 - 0.14 * math.sin(theta + 0.4)) + drift * 8.0,
      h * 0.825 + riseOffset * 0.6,
    ),
    radius: shortSide * 0.44,
    scaleX: 1.48,
    scaleY: 0.38,
    rotation: 0.0,
    color: spectrum.geminiSky,
    opacity: (0.16 + bloom * 0.10).clamp(0.0, 0.30),
  );

  // 9. 轻薄柔雾罩面（把所有色层揉匀成丝绒般的朦胧感，同时稳固顶部与底部系统 UI 的对比度）
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _hallBaseColor.withValues(alpha: 0.64),
          _hallBaseColor.withValues(alpha: 0.12),
          _hallBaseColor.withValues(alpha: 0.04),
          _hallBaseColor.withValues(alpha: 0.12),
          _hallBaseColor.withValues(alpha: 0.68),
        ],
        stops: const [0.0, 0.19, 0.46, 0.79, 1.0],
      ).createShader(rect),
  );

  // 10. 轻触微光涟漪（仅在点击/拖动时淡淡浮现）
  final pointer = motion.pointerNormalized;
  final impulse = motion.impulse;
  if (pointer != null && impulse > 0.01) {
    final touchCenter = Offset(
      w * (0.5 + pointer.dx * 0.5),
      h * (0.5 + pointer.dy * 0.5),
    );
    _drawGaussianPlume(
      canvas: canvas,
      center: touchCenter,
      radius: shortSide * (0.20 + motion.impulsePhase * 0.24),
      scaleX: 1.0,
      scaleY: 1.0,
      rotation: 0.0,
      color: Color.lerp(spectrum.geminiSky, spectrum.primary, 0.45)!,
      opacity: 0.18 * impulse,
    );
  }

  canvas.restore();
}

/// 6 阶真实高斯衰减椭圆光雾（无边缘硬切，无全屏模糊卷积开销）。
void _drawGaussianPlume({
  required Canvas canvas,
  required Offset center,
  required double radius,
  required double scaleX,
  required double scaleY,
  required double rotation,
  required Color color,
  required double opacity,
}) {
  final alpha = opacity.clamp(0.0, 1.0);
  if (alpha <= 0.002 || radius <= 1.0) return;

  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(rotation);
  canvas.scale(scaleX, scaleY);

  final bounds = Rect.fromCircle(center: Offset.zero, radius: radius);
  final paint = Paint()
    ..shader = RadialGradient(
      colors: [
        color.withValues(alpha: alpha),
        color.withValues(alpha: alpha * 0.78),
        color.withValues(alpha: alpha * 0.48),
        color.withValues(alpha: alpha * 0.21),
        color.withValues(alpha: alpha * 0.055),
        color.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.20, 0.40, 0.62, 0.82, 1.0],
    ).createShader(bounds);

  canvas.drawCircle(Offset.zero, radius, paint);
  canvas.restore();
}

/// 沿椭圆轨迹公转的柔和拖尾光斑，带来连续的流光方向感。
void _drawOrbitalFlowCrest({
  required Canvas canvas,
  required Offset center,
  required double rx,
  required double ry,
  required double angle,
  required double radius,
  required Color color,
  required double opacity,
}) {
  final x = center.dx + math.cos(angle) * rx;
  final y = center.dy + math.sin(angle) * ry;
  final tangentAngle = math.atan2(math.cos(angle) * ry, -math.sin(angle) * rx);
  _drawGaussianPlume(
    canvas: canvas,
    center: Offset(x, y),
    radius: radius,
    scaleX: 1.48,
    scaleY: 0.76,
    rotation: tangentAngle,
    color: color,
    opacity: opacity,
  );
}

/// 通过连续交叠的柔雾椭圆光簇沿正弦弧线编织出丝绒感 Gemini 流光丝带。
void _drawHazyFlowRibbon({
  required Canvas canvas,
  required Size size,
  required double yBase,
  required double archLift,
  required double amplitude,
  required double puffRadius,
  required double stretchX,
  required double stretchY,
  required double theta,
  required double phaseShift,
  required List<Color> colors,
  required double opacity,
}) {
  if (opacity <= 0.002 || colors.isEmpty) return;
  const puffCount = 9;
  final startX = -size.width * 0.10;
  final spanX = size.width * 1.20;

  for (var i = 0; i < puffCount; i++) {
    final u = i / (puffCount - 1);
    final x = startX + spanX * u;
    final arch = archLift * math.sin(u * math.pi);
    final wave =
        math.sin(u * _tau + theta + phaseShift) * 0.72 +
        math.sin(u * _tau * 1.6 - theta + phaseShift * 1.3) * 0.28;
    final y = yBase + arch + amplitude * wave;

    final edgeFade = 0.28 + 0.72 * math.sin(u * math.pi);
    final colorPos =
        (u * (colors.length - 1) +
                (math.sin(theta + phaseShift) * 0.35 + 0.35))
            .clamp(0.0, (colors.length - 1).toDouble());
    final idx0 = colorPos.floor();
    final idx1 = math.min(idx0 + 1, colors.length - 1);
    final frac = colorPos - idx0;
    final puffColor = Color.lerp(colors[idx0], colors[idx1], frac)!;

    final slope = math.cos(u * _tau + theta + phaseShift) * 0.18;
    _drawGaussianPlume(
      canvas: canvas,
      center: Offset(x, y),
      radius: puffRadius * (0.86 + 0.20 * math.sin(u * math.pi)),
      scaleX: stretchX,
      scaleY: stretchY,
      rotation: slope,
      color: puffColor,
      opacity: opacity * edgeFade,
    );
  }
}

/// 围绕焦点卡片缓慢旋转的宽肩羽化棱镜光幕（无明显圆环棱角，融入朦胧氛围）。
void _drawOrganicHaloVeil({
  required Canvas canvas,
  required Offset center,
  required double radiusX,
  required double radiusY,
  required double tiltAngle,
  required double rotationAngle,
  required List<Color> colors,
  required double opacity,
}) {
  final alpha = opacity.clamp(0.0, 1.0);
  if (alpha <= 0.002 || radiusX <= 1.0 || radiusY <= 1.0) return;

  final maxR = math.max(radiusX, radiusY);
  // 留足倾斜后的外扩包围盒，避免旋转椭圆在离屏层边界被裁出直线接缝。
  final safeSpan = maxR * 2.4;
  final layerRect = Rect.fromCenter(
    center: center,
    width: safeSpan,
    height: safeSpan,
  );

  canvas.saveLayer(layerRect, Paint());
  canvas.translate(center.dx, center.dy);
  canvas.rotate(tiltAngle);
  canvas.scale(radiusX / maxR, radiusY / maxR);

  final circleBounds = Rect.fromCircle(center: Offset.zero, radius: maxR);
  canvas.drawCircle(
    Offset.zero,
    maxR,
    Paint()
      ..shader = SweepGradient(
        transform: GradientRotation(rotationAngle),
        colors: [
          for (final c in colors) c.withValues(alpha: alpha),
        ],
      ).createShader(circleBounds),
  );

  // 宽肩高斯环形羽化：内外交界均柔和散开，避免形成生硬「甜甜圈」圈痕。
  canvas.drawCircle(
    Offset.zero,
    maxR,
    Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = const RadialGradient(
        colors: [
          Color(0x18000000),
          Color(0x30000000),
          Color(0x7A000000),
          Color(0xC2000000),
          Color(0x88000000),
          Color(0x2E000000),
          Color(0x00000000),
        ],
        stops: [0.0, 0.16, 0.34, 0.54, 0.72, 0.88, 1.0],
      ).createShader(circleBounds),
  );

  canvas.restore();
}

/// 极柔和的椭圆共鸣扩散波纹（宽幅羽化环，传达匹配检索与心跳共鸣感）。
void _drawSoftResonanceRipple({
  required Canvas canvas,
  required Offset center,
  required double radiusX,
  required double radiusY,
  required Color color,
  required double opacity,
}) {
  final alpha = opacity.clamp(0.0, 1.0);
  if (alpha <= 0.002 || radiusX <= 1.0 || radiusY <= 1.0) return;

  final maxR = math.max(radiusX, radiusY);
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(radiusX / maxR, radiusY / maxR);

  final bounds = Rect.fromCircle(center: Offset.zero, radius: maxR);
  canvas.drawCircle(
    Offset.zero,
    maxR,
    Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: 0.0),
          color.withValues(alpha: 0.0),
          color.withValues(alpha: alpha * 0.24),
          color.withValues(alpha: alpha),
          color.withValues(alpha: alpha * 0.36),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.58, 0.70, 0.81, 0.91, 1.0],
      ).createShader(bounds),
  );

  canvas.restore();
}
