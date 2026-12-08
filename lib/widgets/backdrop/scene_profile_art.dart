import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';
import 'game_vector_primitives.dart';

/// Renders a refined deep-space orbital dot-matrix halo and subtle horizon wave
/// for the Profile page in muted champagne-gold & midnight indigo.
void drawProfileScene(Canvas canvas, Size size, GameBackdropMotion motion) {
  const mutedGold = Color(0xFFCCB078);
  const midnightIndigo = Color(0xFF606AC4);
  final shift = motion.parallaxShift(maxY: 14, maxX: 10, gyroWeight: 9);
  final scale = (size.shortestSide / 390.0).clamp(0.80, 1.25);

  drawVoidAtmosphere(
    canvas,
    size,
    primaryTint: midnightIndigo,
    secondaryTint: mutedGold,
    primaryAnchor: const Offset(0.78, 0.18),
    secondaryAnchor: const Offset(0.18, 0.82),
    shift: shift,
    glowStrength: 0.82,
  );

  // Understated tilted 3D orbital dot-matrix ring halo behind top profile card.
  final orbitCenter =
      Offset(size.width * 0.78, size.height * 0.19) + shift * 0.65;
  drawOrbitalDotHalo(
    canvas,
    center: orbitCenter,
    radius: 132.0 * scale,
    motion: motion,
    primaryColor: mutedGold,
    secondaryColor: midnightIndigo,
    ringCount: 6,
    dotsPerRing: 44,
    tiltAngle: -0.26,
    squashY: 0.35,
    meshAlpha: 0.082,
    dotAlpha: 0.31,
  );

  // Quiet lower sweeping dot-matrix horizon wave.
  drawPerspectiveDotWaveMesh(
    canvas,
    size,
    motion: motion,
    ridgeColor: midnightIndigo,
    troughColor: mutedGold,
    startFrac: const Offset(-0.18, 0.86),
    endFrac: const Offset(1.18, 0.54),
    archHeightFrac: 0.145,
    depthSpreadFrac: 0.27,
    cols: 34,
    rows: 12,
    meshAlpha: 0.072,
    dotAlpha: 0.29,
    dotBaseSize: 1.48,
    waveFrequency: 4.6,
    waveAmplitude: 7.4,
    phaseOffset: 0.9,
    ridgeGlowAlpha: 0.045,
    denseSubDots: true,
  );

  drawSoftReadingMask(canvas, size, centerAlpha: 0.26, edgeAlpha: 0.26);
  drawSubtlePointerRipple(
    canvas,
    size,
    pointerNorm: motion.pointerNormalized,
    impulse: motion.impulse,
    phase: motion.impulsePhase,
    color: mutedGold,
  );
}

/// Minimalist deep-space dot-matrix wave backdrop shared by secondary screens,
/// auth screens, and companion workspace pages.
void drawGeneralScene(
  Canvas canvas,
  Size size,
  GameBackdropMotion motion, {
  required Color accent,
}) {
  final ridge = Color.lerp(const Color(0xFF4674CC), accent, 0.30)!;
  const trough = Color(0xFF4B5694);
  final shift = motion.parallaxShift(maxY: 12, maxX: 8, gyroWeight: 8);

  drawVoidAtmosphere(
    canvas,
    size,
    primaryTint: ridge,
    secondaryTint: trough,
    primaryAnchor: const Offset(0.82, 0.16),
    secondaryAnchor: const Offset(0.16, 0.84),
    shift: shift,
    glowStrength: 0.74,
  );

  drawPerspectiveDotWaveMesh(
    canvas,
    size,
    motion: motion,
    ridgeColor: ridge,
    troughColor: trough,
    startFrac: const Offset(-0.18, 0.84),
    endFrac: const Offset(1.18, 0.52),
    archHeightFrac: 0.135,
    depthSpreadFrac: 0.26,
    cols: 32,
    rows: 11,
    meshAlpha: 0.068,
    dotAlpha: 0.26,
    dotBaseSize: 1.42,
    waveFrequency: 4.5,
    waveAmplitude: 6.8,
    phaseOffset: 0.4,
    ridgeGlowAlpha: 0.040,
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
