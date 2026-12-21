import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';
import 'game_vector_primitives.dart';

/// Renders a refined deep-space orbital dot-matrix halo and subtle horizon wave
/// for the Profile page in muted champagne-gold & midnight indigo.
void drawProfileScene(Canvas canvas, Size size, GameBackdropMotion motion) {
  const honorGold = Color(0xFFD97706);
  const freshLime = Color(0xFF65A30D);
  final shift = motion.parallaxShift(maxY: 14, maxX: 10, gyroWeight: 9);
  final scale = (size.shortestSide / 390.0).clamp(0.80, 1.25);

  drawVoidAtmosphere(
    canvas,
    size,
    primaryTint: freshLime,
    secondaryTint: honorGold,
    primaryAnchor: const Offset(0.78, 0.18),
    secondaryAnchor: const Offset(0.18, 0.82),
    shift: shift,
    glowStrength: 0.78,
  );

  // Understated tilted 3D orbital dot-matrix ring halo behind top profile card.
  final orbitCenter =
      Offset(size.width * 0.78, size.height * 0.19) + shift * 0.65;
  drawOrbitalDotHalo(
    canvas,
    center: orbitCenter,
    radius: 132.0 * scale,
    motion: motion,
    primaryColor: honorGold,
    secondaryColor: freshLime,
    ringCount: 5,
    dotsPerRing: 36,
    tiltAngle: -0.26,
    squashY: 0.35,
    meshAlpha: 0.024,
    dotAlpha: 0.085,
  );

  // Quiet lower sweeping dot-matrix horizon wave.
  drawPerspectiveDotWaveMesh(
    canvas,
    size,
    motion: motion,
    ridgeColor: freshLime,
    troughColor: honorGold,
    startFrac: const Offset(-0.18, 0.86),
    endFrac: const Offset(1.18, 0.54),
    archHeightFrac: 0.14,
    depthSpreadFrac: 0.25,
    cols: 28,
    rows: 10,
    meshAlpha: 0.024,
    dotAlpha: 0.082,
    dotBaseSize: 1.26,
    waveFrequency: 4.6,
    waveAmplitude: 6.5,
    phaseOffset: 0.9,
    ridgeGlowAlpha: 0.016,
    denseSubDots: false,
  );

  drawSoftReadingMask(canvas, size, centerAlpha: 0.34, edgeAlpha: 0.30);
  drawSubtlePointerRipple(
    canvas,
    size,
    pointerNorm: motion.pointerNormalized,
    impulse: motion.impulse,
    phase: motion.impulsePhase,
    color: honorGold,
  );
}

/// Minimalist airy daylight dot-matrix wave backdrop shared by secondary screens,
/// auth screens, and companion workspace pages.
void drawGeneralScene(
  Canvas canvas,
  Size size,
  GameBackdropMotion motion, {
  required Color accent,
}) {
  final ridge = Color.lerp(const Color(0xFF65A30D), accent, 0.65)!;
  final trough = Color.lerp(const Color(0xFF0D9488), accent, 0.45)!;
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
    archHeightFrac: 0.13,
    depthSpreadFrac: 0.24,
    cols: 26,
    rows: 9,
    meshAlpha: 0.026,
    dotAlpha: 0.088,
    dotBaseSize: 1.25,
    waveFrequency: 4.5,
    waveAmplitude: 6.0,
    phaseOffset: 0.4,
    ridgeGlowAlpha: 0.018,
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
