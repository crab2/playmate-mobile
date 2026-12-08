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
    depthSpreadFrac: 0.16,
    cols: 30,
    rows: 8,
    meshAlpha: 0.050,
    dotAlpha: 0.19,
    dotBaseSize: 1.32,
    waveFrequency: 4.5,
    waveAmplitude: 6.2,
    phaseOffset: channel * 0.85,
    ridgeGlowAlpha: 0.032,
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
    archHeightFrac: 0.17,
    depthSpreadFrac: 0.30,
    cols: 38,
    rows: 14,
    meshAlpha: 0.085,
    dotAlpha: 0.34,
    dotBaseSize: 1.54,
    waveFrequency: 5.1,
    waveAmplitude: 8.8,
    phaseOffset: 0.6 + channel * 0.9,
    ridgeGlowAlpha: 0.055,
    denseSubDots: true,
  );

  drawSoftReadingMask(canvas, size, centerAlpha: 0.26, edgeAlpha: 0.24);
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
  const supportMint = Color(0xFF42C4AA);
  const serviceCyanLime = Color(0xFF6FB392);
  const companionViolet = Color(0xFF8373EB);
  if (channel <= 1.0) {
    return Color.lerp(supportMint, serviceCyanLime, channel)!;
  }
  return Color.lerp(serviceCyanLime, companionViolet, channel - 1.0)!;
}

Color _channelTroughColor(double channel) {
  const supportBlue = Color(0xFF3A6DD4);
  const serviceIndigo = Color(0xFF4767CC);
  const companionRose = Color(0xFF984B7E);
  if (channel <= 1.0) {
    return Color.lerp(supportBlue, serviceIndigo, channel)!;
  }
  return Color.lerp(serviceIndigo, companionRose, channel - 1.0)!;
}
