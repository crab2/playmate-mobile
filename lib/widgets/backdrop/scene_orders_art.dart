import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';
import 'game_vector_primitives.dart';

/// Renders a calm, ultra-weakened flowing contour dot-matrix mesh for Orders
/// so dense order cards and timelines stay completely legible.
void drawOrdersScene(Canvas canvas, Size size, GameBackdropMotion motion) {
  final phase = motion.phaseProgress.clamp(0.0, 3.0);
  final ridge = _ordersRidgeTint(phase);
  const trough = Color(0xFF3E62AC);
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
    depthSpreadFrac: 0.16,
    cols: 30,
    rows: 8,
    meshAlpha: 0.048,
    dotAlpha: 0.18,
    dotBaseSize: 1.30,
    waveFrequency: 4.3,
    waveAmplitude: 5.8,
    phaseOffset: phase * 0.55,
    ridgeGlowAlpha: 0.028,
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
    archHeightFrac: 0.125,
    depthSpreadFrac: 0.27,
    cols: 34,
    rows: 12,
    meshAlpha: 0.072,
    dotAlpha: 0.28,
    dotBaseSize: 1.46,
    waveFrequency: 4.8,
    waveAmplitude: 7.5,
    phaseOffset: 1.1 + phase * 0.65,
    ridgeGlowAlpha: 0.045,
    denseSubDots: true,
  );

  drawSoftReadingMask(canvas, size, centerAlpha: 0.28, edgeAlpha: 0.26);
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
    Color(0xFF4D9ED4), // 全部：冷钢蓝
    Color(0xFFC8A05E), // 待处理：低饱和琥珀
    Color(0xFF8372DC), // 进行中：暮色靛紫
    Color(0xFF52B890), // 已完成：静谧翠青
  ];
  final clamped = phase.clamp(0.0, 3.0);
  final lower = clamped.floor();
  final upper = clamped.ceil();
  return Color.lerp(palette[lower], palette[upper], clamped - lower) ??
      palette[0];
}
