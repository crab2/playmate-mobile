import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';

const double _tau = math.pi * 2.0;
const Color _hallBaseColor = Color(0xFFF2F2F7);
const Color _daylightEdge = Color(0xFFF4F7FA);
const Color _daylightCore = Color(0xFFFAFDFB);

/// 首页双屏背景入口：
/// - 精选大厅（`morph = 0.0`）：保持 Apple HIG 扁平系统分组灰底（`#F2F2F7`）；
/// - 心愿匹配（`morph = 1.0`）：呈现「日光清透 · 青柠薄荷微光舞台」，以高明度纯净冷白画布为底，
///   仅叠加同色系邻近色清透日光漫射、极细星轨弧线与卡片托光，彻底避免跨色相混色发脏发灰；
/// - 双屏切换与拖拽期间（`0.0 < morph < 1.0`）：在纯平灰底与清透微光舞台之间无缝溶合。
void drawHomeScene(Canvas canvas, Size size, GameBackdropMotion motion) {
  if (size.isEmpty) return;

  final rect = Offset.zero & size;
  canvas.drawRect(rect, Paint()..color = _hallBaseColor);

  final morph = motion.effectiveHomeMorph.clamp(0.0, 1.0);
  if (morph <= 0.001) return;

  if (morph >= 0.999) {
    _drawWishMatchDaylightStage(canvas, size, motion, morph: 1.0);
    return;
  }

  final wishAlpha = Curves.easeInOutCubic.transform(morph).clamp(0.0, 1.0);
  canvas.saveLayer(
    rect,
    Paint()..color = Color.fromRGBO(255, 255, 255, wishAlpha),
  );
  _drawWishMatchDaylightStage(canvas, size, motion, morph: morph);
  canvas.restore();
}

/// 高明度同色系清透色板（严格锁定青柠 × 薄荷 × 清空邻近色区间，杜绝紫/灰混色发浊）。
class _DaylightStagePalette {
  const _DaylightStagePalette({
    required this.limeGlow,
    required this.mintGlow,
    required this.skyHint,
    required this.orbitLine,
    required this.orbitAccent,
    required this.dotColor,
  });

  final Color limeGlow;
  final Color mintGlow;
  final Color skyHint;
  final Color orbitLine;
  final Color orbitAccent;
  final Color dotColor;

  static _DaylightStagePalette fromTheme(Color rawPrimary, Color rawSecondary) {
    // 将心愿主题色柔和收束到高明度、低浑浊度的清透浅色，仅作为微幅色温点缀
    final tintedPrimary = _cleanPastelTint(rawPrimary);
    final tintedSecondary = _cleanPastelTint(rawSecondary);

    final limeGlow = Color.lerp(
      const Color(0xFFDCF986), // 品牌日光青柠柔光
      tintedPrimary,
      0.16,
    )!;
    final mintGlow = Color.lerp(
      const Color(0xFFC2F5EA), // 冰川清透薄荷柔光
      tintedSecondary,
      0.18,
    )!;
    final skyHint = Color.lerp(
      const Color(0xFFD8F2FE), // 极淡晴空微光
      tintedSecondary,
      0.12,
    )!;

    return _DaylightStagePalette(
      limeGlow: limeGlow,
      mintGlow: mintGlow,
      skyHint: skyHint,
      orbitLine: const Color(0xFF94A3B8),
      orbitAccent: const Color(0xFF4A7A00),
      dotColor: const Color(0xFFC8F53B),
    );
  }

  /// 将任意心愿主题色转为极清透的高明度水洗色，避免冷暖补色在浅底上叠加发灰。
  static Color _cleanPastelTint(Color color) {
    final hsl = HSLColor.fromColor(color);
    // 将容易在青柠底上发脏的紫/品红区间柔和映射至清透薄荷/晴空区间
    var hue = hsl.hue;
    if (hue > 235.0 && hue < 330.0) {
      hue = 175.0 + (hue - 235.0) * 0.25;
    }
    return HSLColor.fromAHSL(
      1.0,
      hue % 360.0,
      hsl.saturation.clamp(0.45, 0.72),
      0.82,
    ).toColor();
  }
}

/// 心愿匹配「日光清透 · 青柠薄荷微光舞台」背景绘制。
void _drawWishMatchDaylightStage(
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
  final shift = motion.parallaxShift(
    maxY: 10,
    maxX: 8,
    pointerWeight: 4,
    gyroWeight: 6,
  );

  final palette = _DaylightStagePalette.fromTheme(
    motion.wishPrimaryColor,
    motion.wishSecondaryColor,
  );

  final riseOffset = (1.0 - morph) * h * 0.06;
  final stageCenter = Offset(
    w * 0.50 + shift.dx * 0.40 + drift * 18.0,
    h * 0.455 + shift.dy * 0.30 + riseOffset,
  );

  final breath = (math.sin(theta) + 1.0) * 0.5;
  final orbitAngle = theta * 0.65 + drift * 0.48;

  canvas.save();
  canvas.clipRect(rect);

  // 1. 纯净高明度冷白日光基底（彻底告别灰底闷感，上下无缝过渡至大厅底色）
  canvas.drawRect(
    rect,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _daylightEdge,
          _daylightCore,
          Color(0xFFF6FBF9),
          _daylightEdge,
        ],
        stops: [0.0, 0.26, 0.74, 1.0],
      ).createShader(rect),
  );

  // 2. 双组对角清透邻近色日光漫射（仅青柠 + 薄荷，低饱和高明度，叠加更通透绝不发灰）
  // 左上：柔和日光青柠云
  _drawCleanDiffusionGlow(
    canvas: canvas,
    center: Offset(
      w * (0.20 + 0.05 * math.cos(theta)) + shift.dx * 0.35 + drift * 14.0,
      h * (0.24 + 0.025 * math.sin(theta)) + riseOffset * 0.6,
    ),
    radius: shortSide * (0.86 + 0.04 * breath + bloom * 0.08),
    scaleX: 1.22,
    scaleY: 0.96,
    rotation: -0.18,
    color: palette.limeGlow,
    opacity: (0.34 + bloom * 0.12).clamp(0.0, 0.50),
  );

  // 右下：清透冰川薄荷云
  _drawCleanDiffusionGlow(
    canvas: canvas,
    center: Offset(
      w * (0.82 - 0.05 * math.cos(theta + 0.6)) - shift.dx * 0.30 + drift * 10.0,
      h * (0.64 - 0.025 * math.sin(theta + 0.6)) + riseOffset * 0.7,
    ),
    radius: shortSide * (0.88 + 0.04 * (1.0 - breath) + bloom * 0.08),
    scaleX: 1.18,
    scaleY: 1.02,
    rotation: 0.22,
    color: palette.mintGlow,
    opacity: (0.36 + bloom * 0.10).clamp(0.0, 0.50),
  );

  // 右上极轻晴空透气微光（保持上半区空气感，衬托白色心愿胶囊）
  _drawCleanDiffusionGlow(
    canvas: canvas,
    center: Offset(
      w * 0.78 + shift.dx * 0.2,
      h * 0.20 + riseOffset * 0.4,
    ),
    radius: shortSide * 0.64,
    scaleX: 1.15,
    scaleY: 0.88,
    rotation: 0.0,
    color: palette.skyHint,
    opacity: 0.24 + bloom * 0.06,
  );

  // 3. 焦点卡中心纯净珠光聚光垫（提亮卡片四周空气感，凸显 3D 卡片层次）
  _drawCleanDiffusionGlow(
    canvas: canvas,
    center: stageCenter,
    radius: shortSide * (0.56 + 0.03 * breath + bloom * 0.10),
    scaleX: 1.02,
    scaleY: 1.24,
    rotation: 0.0,
    color: Colors.white,
    opacity: (0.68 + bloom * 0.14).clamp(0.0, 0.86),
  );

  // 4. 极细精密星轨弧线（呼应卡背「战术星轨」设计语言，克制不抢主体）
  _drawSubtleStarOrbits(
    canvas: canvas,
    center: stageCenter,
    shortSide: shortSide,
    orbitAngle: orbitAngle,
    bloom: bloom,
    lineColor: palette.orbitLine,
    accentColor: palette.orbitAccent,
    dotColor: palette.dotColor,
  );

  // 5. 3D 卡片正下方极轻柔的悬浮舞台托影（让卡片稳稳“浮”在展台上）
  _drawCleanDiffusionGlow(
    canvas: canvas,
    center: Offset(
      stageCenter.dx,
      stageCenter.dy + h * 0.215,
    ),
    radius: shortSide * 0.42,
    scaleX: 1.38,
    scaleY: 0.24,
    rotation: 0.0,
    color: const Color(0xFF94A3B8),
    opacity: 0.11,
  );

  // 6. 切换心愿或「重新匹配」时释放一道干净的细线共鸣光环
  if (bloom > 0.01) {
    final expand = Curves.easeOutCubic.transform(1.0 - bloom);
    final ringRadius = shortSide * (0.34 + expand * 0.44);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = palette.orbitAccent.withValues(alpha: bloom * 0.24);
    canvas.drawCircle(stageCenter, ringRadius, ringPaint);

    _drawCleanDiffusionGlow(
      canvas: canvas,
      center: stageCenter,
      radius: shortSide * (0.42 + expand * 0.26),
      scaleX: 1.0,
      scaleY: 1.15,
      rotation: 0.0,
      color: palette.limeGlow,
      opacity: bloom * 0.22,
    );
  }

  // 7. 底部「重新匹配」按钮下方极轻柔青柠微光池，与主 CTA 形成呼应
  _drawCleanDiffusionGlow(
    canvas: canvas,
    center: Offset(
      w * 0.50 + drift * 10.0,
      h * 0.845 + riseOffset * 0.5,
    ),
    radius: shortSide * (0.48 + bloom * 0.08),
    scaleX: 1.50,
    scaleY: 0.40,
    rotation: 0.0,
    color: palette.limeGlow,
    opacity: (0.24 + bloom * 0.12).clamp(0.0, 0.38),
  );

  // 8. 极轻薄的顶底纯净收边（仅确保顶栏与底栏可读性，中间 74% 区域完全通透零灰雾）
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _hallBaseColor.withValues(alpha: 0.55),
          _hallBaseColor.withValues(alpha: 0.0),
          _hallBaseColor.withValues(alpha: 0.0),
          _hallBaseColor.withValues(alpha: 0.58),
        ],
        stops: const [0.0, 0.14, 0.86, 1.0],
      ).createShader(rect),
  );

  // 9. 轻触微光涟漪（仅在手势点击/拖动时淡淡浮现）
  final pointer = motion.pointerNormalized;
  final impulse = motion.impulse;
  if (pointer != null && impulse > 0.01) {
    final touchCenter = Offset(
      w * (0.5 + pointer.dx * 0.5),
      h * (0.5 + pointer.dy * 0.5),
    );
    _drawCleanDiffusionGlow(
      canvas: canvas,
      center: touchCenter,
      radius: shortSide * (0.16 + motion.impulsePhase * 0.18),
      scaleX: 1.0,
      scaleY: 1.0,
      rotation: 0.0,
      color: palette.limeGlow,
      opacity: 0.16 * impulse,
    );
  }

  canvas.restore();
}

/// 干净顺滑的 5 阶高斯漫射光斑（无硬边、无离屏卷积开销）。
void _drawCleanDiffusionGlow({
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
        color.withValues(alpha: alpha * 0.72),
        color.withValues(alpha: alpha * 0.36),
        color.withValues(alpha: alpha * 0.10),
        color.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.26, 0.54, 0.80, 1.0],
    ).createShader(bounds);

  canvas.drawCircle(Offset.zero, radius, paint);
  canvas.restore();
}

/// 卡片后方极克制的双道精密星轨弧线与 2 颗清透星点，增强空间建筑感。
void _drawSubtleStarOrbits({
  required Canvas canvas,
  required Offset center,
  required double shortSide,
  required double orbitAngle,
  required double bloom,
  required Color lineColor,
  required Color accentColor,
  required Color dotColor,
}) {
  final outerR = shortSide * (0.49 + bloom * 0.02);
  final innerRx = shortSide * 0.45;
  final innerRy = shortSide * 0.25;

  // 外层正圆细星轨
  canvas.drawCircle(
    center,
    outerR,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = lineColor.withValues(alpha: 0.11 + bloom * 0.05),
  );

  // 内层轻倾角椭圆星轨 + 2 颗沿轨缓慢移动的微星点
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(-0.24);

  final ellipseRect = Rect.fromCenter(
    center: Offset.zero,
    width: innerRx * 2.0,
    height: innerRy * 2.0,
  );
  canvas.drawOval(
    ellipseRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = accentColor.withValues(alpha: 0.09 + bloom * 0.05),
  );

  // 星点 1（活力青柠 + 深绿细边）
  final p1 = Offset(
    math.cos(orbitAngle) * innerRx,
    math.sin(orbitAngle) * innerRy,
  );
  canvas.drawCircle(
    p1,
    3.0,
    Paint()..color = dotColor.withValues(alpha: 0.82),
  );
  canvas.drawCircle(
    p1,
    3.0,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = accentColor.withValues(alpha: 0.42),
  );

  // 星点 2（对侧清透薄荷微点）
  final p2 = Offset(
    math.cos(orbitAngle + math.pi) * innerRx,
    math.sin(orbitAngle + math.pi) * innerRy,
  );
  canvas.drawCircle(
    p2,
    2.4,
    Paint()..color = const Color(0xFF14B8A6).withValues(alpha: 0.48),
  );

  canvas.restore();
}
