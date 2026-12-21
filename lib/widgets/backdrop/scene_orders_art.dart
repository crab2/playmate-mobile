import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';
import 'game_vector_primitives.dart';

/// Renders a calm, ultra-weakened flowing contour dot-matrix mesh for Orders
/// so dense order cards and timelines stay completely legible.
void drawOrdersScene(Canvas canvas, Size size, GameBackdropMotion motion) {
  final phase = motion.phaseProgress.clamp(0.0, 3.0);
  final ridge = _ordersRidgeTint(phase);
  const trough = Color(0xFF0D9488);
  final shift = motion.parallaxShift(maxY: 14, maxX: 10, gyroWeight: 9);

  drawVoidAtmosphere(
    canvas,
    size,
    primaryTint: ridge,
    secondaryTint: trough,
    primaryAnchor: const Offset(0.82, 0.16),
    secondaryAnchor: const Offset(0.18, 0.84),
    shift: shift,
    glowStrength: 0.78,
  );

  // Subtle upper contour lattice band.
  drawPerspectiveDotWaveMesh(
    canvas,
    size,
    motion: motion,
    ridgeColor: ridge,
    troughColor: trough,
    startFrac: const Offset(-0.18, 0.25),
    endFrac: const Offset(1.18, 0.16),
    archHeightFrac: 0.068,
    depthSpreadFrac: 0.15,
    cols: 24,
    rows: 7,
    meshAlpha: 0.020,
    dotAlpha: 0.065,
    dotBaseSize: 1.18,
    waveFrequency: 4.3,
    waveAmplitude: 5.2,
    phaseOffset: phase * 0.55,
    ridgeGlowAlpha: 0.014,
    denseSubDots: false,
  );

  // Serene lower perspective contour dot-matrix wave.
  drawPerspectiveDotWaveMesh(
    canvas,
    size,
    motion: motion,
    ridgeColor: ridge,
    troughColor: trough,
    startFrac: const Offset(-0.18, 0.78),
    endFrac: const Offset(1.18, 0.62),
    archHeightFrac: 0.12,
    depthSpreadFrac: 0.25,
    cols: 30,
    rows: 10,
    meshAlpha: 0.028,
    dotAlpha: 0.095,
    dotBaseSize: 1.28,
    waveFrequency: 4.8,
    waveAmplitude: 6.8,
    phaseOffset: 1.1 + phase * 0.65,
    ridgeGlowAlpha: 0.020,
    denseSubDots: false,
  );

  drawSoftReadingMask(canvas, size, centerAlpha: 0.34, edgeAlpha: 0.30);
  drawSubtlePointerRipple(
    canvas,
    size,
    pointerNorm: motion.pointerNormalized,
    impulse: motion.impulse,
    phase: motion.impulsePhase,
    color: ridge,
  );
}

Color _ordersRidgeTint(double phase) {
  const palette = [
    Color(0xFF65A30D), // 全部：活力青柠绿
    Color(0xFFD97706), // 待处理：柔和琥珀金
    Color(0xFF0D9488), // 进行中：清透薄荷青
    Color(0xFF15803D), // 已完成：翡翠绿
  ];
  final clamped = phase.clamp(0.0, 3.0);
  final lower = clamped.floor();
  final upper = clamped.ceil();
  return Color.lerp(palette[lower], palette[upper], clamped - lower) ??
      palette[0];
}
