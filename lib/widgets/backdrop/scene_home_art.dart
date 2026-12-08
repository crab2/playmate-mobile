import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';
import 'game_vector_primitives.dart';

/// Renders the SpaceXSI-inspired Home backdrop:
/// a wide sculptural 3D Black-Hole Event Horizon embedded within a sweeping
/// relativistic dot-matrix & fine vector wireframe wave mesh that responds
/// smoothly to phone gyroscope tilt and wave motion.
void drawHomeScene(Canvas canvas, Size size, GameBackdropMotion motion) {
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
  // Wide and softly feathered so it feels architectural, never abrupt.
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

  // 4. Primary SpaceXSI-style sweeping curved dot-matrix & wireframe wave arc,
  // gently warped by the black hole's gravitational field.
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
