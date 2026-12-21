import 'package:flutter/material.dart';

import 'game_backdrop_motion.dart';
import 'game_vector_primitives.dart';

/// Renders the understated dot-matrix & geodesic wave field for Find Playmate.
/// Smoothly glides its muted horizon tint across Support / Services / Companions
/// while undulating subtly with phone gyroscope tilt.
void drawFindScene(Canvas canvas, Size size, GameBackdropMotion motion) {
  final channel = motion.channelProgress.clamp(0.0, 2.0);
  final ridge = _channelRidgeColor(channel);
  final trough = _channelTroughColor(channel);
  final channelShift = (channel - 1.0) * -0.05;
  final shift = motion.parallaxShift(maxY: 15, maxX: 12, gyroWeight: 10);

  drawVoidAtmosphere(
    canvas,
    size,
    primaryTint: ridge,
    secondaryTint: trough,
    primaryAnchor: Offset((0.28 + channel * 0.22).clamp(0.18, 0.82), 0.18),
    secondaryAnchor: const Offset(0.76, 0.84),
    shift: shift,
    glowStrength: 0.84,
  );

  // Upper subtle horizon filament.
  drawPerspectiveDotWaveMesh(
    canvas,
    size,
    motion: motion,
    ridgeColor: trough,
    troughColor: ridge,
    startFrac: Offset(-0.18 + channelShift, 0.26),
    endFrac: Offset(1.16 + channelShift, 0.11),
    archHeightFrac: 0.08,
    depthSpreadFrac: 0.15,
    cols: 24,
    rows: 7,
    meshAlpha: 0.020,
    dotAlpha: 0.068,
    dotBaseSize: 1.18,
    waveFrequency: 4.5,
    waveAmplitude: 5.5,
    phaseOffset: channel * 0.85,
    ridgeGlowAlpha: 0.015,
    denseSubDots: false,
  );

  // Main sweeping lower-mid dot-matrix wave ribbon.
  drawPerspectiveDotWaveMesh(
    canvas,
    size,
    motion: motion,
    ridgeColor: ridge,
    troughColor: trough,
    startFrac: Offset(-0.18 + channelShift, 0.84),
    endFrac: Offset(1.18 + channelShift, 0.44),
    archHeightFrac: 0.16,
    depthSpreadFrac: 0.28,
    cols: 32,
    rows: 11,
    meshAlpha: 0.030,
    dotAlpha: 0.105,
    dotBaseSize: 1.32,
    waveFrequency: 5.1,
    waveAmplitude: 7.8,
    phaseOffset: 0.6 + channel * 0.9,
    ridgeGlowAlpha: 0.024,
    denseSubDots: false,
  );

  drawSoftReadingMask(canvas, size, centerAlpha: 0.34, edgeAlpha: 0.28);
  drawSubtlePointerRipple(
    canvas,
    size,
    pointerNorm: motion.pointerNormalized,
    impulse: motion.impulse,
    phase: motion.impulsePhase,
    color: ridge,
  );
}

Color _channelRidgeColor(double channel) {
  const supportMint = Color(0xFF0D9488);
  const serviceLime = Color(0xFF65A30D);
  const companionViolet = Color(0xFF7C3AED);
  if (channel <= 1.0) {
    return Color.lerp(supportMint, serviceLime, channel)!;
  }
  return Color.lerp(serviceLime, companionViolet, channel - 1.0)!;
}

Color _channelTroughColor(double channel) {
  const supportSky = Color(0xFF38BDF8);
  const serviceMint = Color(0xFF14B8A6);
  const companionLavender = Color(0xFFA78BFA);
  if (channel <= 1.0) {
    return Color.lerp(supportSky, serviceMint, channel)!;
  }
  return Color.lerp(serviceMint, companionLavender, channel - 1.0)!;
}
