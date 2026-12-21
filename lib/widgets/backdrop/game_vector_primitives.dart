import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'game_backdrop_motion.dart';

/// Paints a crisp, airy daylight canvas (#F5F7FA) with whisper-soft horizon washes.
/// Keeps surface calm and clean so pure white cards and dark ink copy pop effortlessly.
void drawVoidAtmosphere(
  Canvas canvas,
  Size size, {
  required Color primaryTint,
  required Color secondaryTint,
  Offset primaryAnchor = const Offset(0.76, 0.22),
  Offset secondaryAnchor = const Offset(0.18, 0.80),
  Offset shift = Offset.zero,
  double glowStrength = 1.0,
}) {
  final rect = Offset.zero & size;
  const canvasTop = Color(0xFFFBFCFE);
  final topBase = Color.alphaBlend(
    primaryTint.withValues(alpha: 0.028 * glowStrength),
    canvasTop,
  );
  final midBase = Color.alphaBlend(
    secondaryTint.withValues(alpha: 0.012 * glowStrength),
    OriginColors.bg,
  );

  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        [topBase, midBase, OriginColors.bg],
        const [0.0, 0.50, 1.0],
      ),
  );

  // Use high-luminance pastel blend and same-hue zero-alpha stop to avoid
  // premultiplication / RGB-to-black gray muddying on light surfaces.
  final pastelPrimary = Color.lerp(primaryTint, Colors.white, 0.42)!;
  final pastelSecondary = Color.lerp(secondaryTint, Colors.white, 0.44)!;

  final pCenter = Offset(
    size.width * primaryAnchor.dx + shift.dx * 0.35,
    size.height * primaryAnchor.dy + shift.dy * 0.35,
  );
  final pRadius = size.shortestSide * 0.86;
  canvas.drawCircle(
    pCenter,
    pRadius,
    Paint()
      ..shader = ui.Gradient.radial(pCenter, pRadius, [
        pastelPrimary.withValues(alpha: 0.14 * glowStrength),
        pastelPrimary.withValues(alpha: 0.045 * glowStrength),
        pastelPrimary.withValues(alpha: 0.0),
      ], const [0.0, 0.48, 1.0]),
  );

  final sCenter = Offset(
    size.width * secondaryAnchor.dx - shift.dx * 0.28,
    size.height * secondaryAnchor.dy - shift.dy * 0.28,
  );
  final sRadius = size.shortestSide * 0.82;
  canvas.drawCircle(
    sCenter,
    sRadius,
    Paint()
      ..shader = ui.Gradient.radial(sCenter, sRadius, [
        pastelSecondary.withValues(alpha: 0.11 * glowStrength),
        pastelSecondary.withValues(alpha: 0.032 * glowStrength),
        pastelSecondary.withValues(alpha: 0.0),
      ], const [0.0, 0.50, 1.0]),
  );
}

/// Renders a SpaceXSI-inspired sweeping 3D curved dot-matrix & fine vector
/// wireframe wave sheet that undulates smoothly with gyroscope tilt and
/// traveling wave ripples.
void drawPerspectiveDotWaveMesh(
  Canvas canvas,
  Size size, {
  required GameBackdropMotion motion,
  required Color ridgeColor,
  required Color troughColor,
  Offset startFrac = const Offset(-0.18, 0.82),
  Offset endFrac = const Offset(1.18, 0.40),
  double archHeightFrac = 0.20,
  double depthSpreadFrac = 0.34,
  int cols = 42,
  int rows = 16,
  double meshAlpha = 0.11,
  double dotAlpha = 0.44,
  double dotBaseSize = 1.65,
  double waveFrequency = 5.4,
  double waveAmplitude = 10.5,
  double phaseOffset = 0.0,
  double ridgeGlowAlpha = 0.075,
  Offset? gravityCenter,
  double gravityRadius = 0.0,
  double gravityPull = 0.0,
  bool denseSubDots = true,
}) {
  if (cols < 2 || rows < 2) return;

  final w = size.width;
  final h = size.height;
  final start = Offset(w * startFrac.dx, h * startFrac.dy);
  final end = Offset(w * endFrac.dx, h * endFrac.dy);
  final chord = end - start;
  final chordLen = chord.distance;
  if (chordLen < 1) return;

  final tangent = chord / chordLen;
  final normal = Offset(-tangent.dy, tangent.dx);

  final gyro = motion.gyroTilt;
  final wavePhase = motion.wavePhase + phaseOffset;
  final waveEnergy = motion.waveEnergy;
  final waveDir = motion.waveDirection;
  final scrollShift =
      (motion.verticalScroll / (motion.verticalScroll.abs() + 560.0)) * 14.0;
  final pointer = motion.pointerNormalized;
  final pointerPx = pointer == null
      ? null
      : Offset(w * (0.5 + pointer.dx * 0.5), h * (0.5 + pointer.dy * 0.5));

  final totalCount = rows * cols;
  final xs = Float32List(totalCount);
  final ys = Float32List(totalCount);
  final fades = Float32List(totalCount);
  final tones = Float32List(totalCount);

  final archH = h * archHeightFrac;
  final depthH = h * depthSpreadFrac;
  final dynamicAmp = waveAmplitude * (0.72 + waveEnergy * 0.95);
  final gyroDepthX = gyro.dx * 24.0;
  final gyroDepthY = gyro.dy * 19.0;

  for (var r = 0; r < rows; r++) {
    final v = r / (rows - 1); // 0 = outer horizon ridge, 1 = deep trough
    final persp = 1.0 - v * 0.22;
    // Compress rows tighter near the bright outer horizon ridge (SpaceXSI look).
    final rowDepthCurve = math.pow(v, 1.32).toDouble();
    final depthOffset = rowDepthCurve * depthH;

    for (var c = 0; c < cols; c++) {
      final u = c / (cols - 1);
      final idx = r * cols + c;

      final arch = math.sin(u * math.pi) * archH * (1.0 - v * 0.34);

      final directionalProj =
          (u - 0.5) * waveDir.dx * 2.2 + (v - 0.4) * waveDir.dy * 1.8;
      final primaryWave = math.sin(
        u * waveFrequency + v * 2.6 - wavePhase + directionalProj,
      );
      final crossWave = math.cos(
        u * (waveFrequency * 0.58) -
            v * 3.8 +
            wavePhase * 0.72 +
            gyro.dx * 1.65 -
            gyro.dy * 1.2,
      );
      final ripple =
          (primaryWave * 0.68 + crossWave * 0.32) *
          dynamicAmp *
          (0.42 + math.sin(u * math.pi) * 0.58) *
          (1.0 - v * 0.25);

      final uPersp = 0.5 + (u - 0.5) * (0.94 + (1.0 - persp) * 0.30);
      var px =
          start.dx +
          chord.dx * uPersp -
          normal.dx * (arch + ripple) +
          normal.dx * depthOffset +
          gyroDepthX * (0.55 - v) * 0.95 +
          gyro.dx * 8.0;
      var py =
          start.dy +
          chord.dy * uPersp -
          normal.dy * (arch + ripple) +
          normal.dy * depthOffset -
          scrollShift * (0.45 + (1.0 - v) * 0.4) +
          gyroDepthY * (0.55 - v) * 0.95 +
          gyro.dy * 7.0;

      // Optional gravitational lensing warp toward the black hole.
      if (gravityCenter != null && gravityRadius > 1 && gravityPull > 0) {
        final dx = gravityCenter.dx - px;
        final dy = gravityCenter.dy - py;
        final distSq = dx * dx + dy * dy;
        final maxInfluence = gravityRadius * 2.3;
        if (distSq < maxInfluence * maxInfluence && distSq > 4.0) {
          final dist = math.sqrt(distSq);
          final normD = (dist / maxInfluence).clamp(0.0, 1.0);
          final pull = math.pow(1.0 - normD, 2.1).toDouble() * gravityPull;
          final invD = 1.0 / dist;
          px += (dx * invD * 0.80 - dy * invD * 0.38) * pull;
          py += (dy * invD * 0.80 + dx * invD * 0.38) * pull;
        }
      }

      if (pointerPx != null && motion.impulse > 0.01) {
        final pdx = px - pointerPx.dx;
        final pdy = py - pointerPx.dy;
        final pDist = math.sqrt(pdx * pdx + pdy * pdy);
        if (pDist < 155.0) {
          final prox = 1.0 - pDist / 155.0;
          py -= math.sin(prox * math.pi) * 7.0 * motion.impulse;
        }
      }

      xs[idx] = px;
      ys[idx] = py;

      final edgeU = math.sin(u * math.pi).clamp(0.0, 1.0);
      final ridgeHighlight = math.exp(-v * 1.9);
      final tailFade = (1.0 - v * 0.88).clamp(0.0, 1.0);
      final waveCrestBoost = (primaryWave * 0.5 + 0.5) * 0.26 + 0.74;

      fades[idx] =
          (math.pow(edgeU, 0.55).toDouble() *
                  (0.32 + 0.68 * tailFade) *
                  (0.55 + 0.45 * ridgeHighlight) *
                  waveCrestBoost)
              .clamp(0.0, 1.0);

      tones[idx] = (v * 0.92 + (0.5 - primaryWave * 0.5) * 0.16).clamp(0.0, 1.0);
    }
  }

  // 0. Soft atmospheric horizon ribbon glow along the outer crest (SpaceXSI aura).
  if (ridgeGlowAlpha > 0.002) {
    final crestPath = Path()..moveTo(xs[0], ys[0]);
    for (var c = 1; c < cols; c++) {
      crestPath.lineTo(xs[c], ys[c]);
    }
    canvas.drawPath(
      crestPath,
      Paint()
        ..color = ridgeColor.withValues(alpha: ridgeGlowAlpha)
        ..strokeWidth = 22.0
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18)
        ..style = PaintingStyle.stroke,
    );
  }

  // 1. Fine geodesic wireframe vector mesh lines in 3 depth bands.
  if (meshAlpha > 0.001) {
    final nearPath = Path();
    final midPath = Path();
    final farPath = Path();

    for (var r = 0; r < rows; r++) {
      final v = r / (rows - 1);
      final targetPath = v < 0.25
          ? nearPath
          : (v < 0.60 ? midPath : farPath);
      final rowOffset = r * cols;
      targetPath.moveTo(xs[rowOffset], ys[rowOffset]);
      for (var c = 1; c < cols; c++) {
        targetPath.lineTo(xs[rowOffset + c], ys[rowOffset + c]);
      }
    }

    for (var c = 1; c < cols - 1; c += 2) {
      final u = c / (cols - 1);
      final targetPath = (u > 0.18 && u < 0.84) ? midPath : farPath;
      targetPath.moveTo(xs[c], ys[c]);
      for (var r = 1; r < rows; r++) {
        targetPath.lineTo(xs[r * cols + c], ys[r * cols + c]);
      }
    }

    final midColor = Color.lerp(ridgeColor, troughColor, 0.50)!;
    canvas.drawPath(
      farPath,
      Paint()
        ..color = troughColor.withValues(alpha: meshAlpha * 0.42)
        ..strokeWidth = 0.55
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      midPath,
      Paint()
        ..color = midColor.withValues(alpha: meshAlpha * 0.74)
        ..strokeWidth = 0.68
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      nearPath,
      Paint()
        ..color = ridgeColor.withValues(alpha: meshAlpha)
        ..strokeWidth = 0.80
        ..style = PaintingStyle.stroke,
    );
  }

  // 2. Crisp perspective dot matrix batched into 4 color/luminance tiers.
  final ridgeBright = <double>[];
  final ridgeSoft = <double>[];
  final midDots = <double>[];
  final troughDots = <double>[];

  void pushDot(double x, double y, double fade, double tone) {
    if (fade < 0.08) return;
    if (tone < 0.26 && fade > 0.46) {
      ridgeBright
        ..add(x)
        ..add(y);
    } else if (tone < 0.44) {
      ridgeSoft
        ..add(x)
        ..add(y);
    } else if (tone < 0.72) {
      midDots
        ..add(x)
        ..add(y);
    } else {
      troughDots
        ..add(x)
        ..add(y);
    }
  }

  for (var r = 0; r < rows; r++) {
    final rowOffset = r * cols;
    for (var c = 0; c < cols; c++) {
      final idx = rowOffset + c;
      pushDot(xs[idx], ys[idx], fades[idx], tones[idx]);

      if (denseSubDots && c + 1 < cols && r < rows - 1) {
        final next = idx + 1;
        pushDot(
          (xs[idx] + xs[next]) * 0.5,
          (ys[idx] + ys[next]) * 0.5,
          (fades[idx] + fades[next]) * 0.48,
          (tones[idx] + tones[next]) * 0.5,
        );
      }
    }
  }

  final midDotColor = Color.lerp(ridgeColor, troughColor, 0.54)!;
  _drawRawDotBatch(
    canvas,
    troughDots,
    color: troughColor.withValues(alpha: dotAlpha * 0.34),
    diameter: dotBaseSize * 0.86,
  );
  _drawRawDotBatch(
    canvas,
    midDots,
    color: midDotColor.withValues(alpha: dotAlpha * 0.46),
    diameter: dotBaseSize * 0.96,
  );
  _drawRawDotBatch(
    canvas,
    ridgeSoft,
    color: ridgeColor.withValues(alpha: dotAlpha * 0.54),
    diameter: dotBaseSize * 1.05,
  );
  _drawRawDotBatch(
    canvas,
    ridgeBright,
    color: ridgeColor.withValues(alpha: dotAlpha * 0.68),
    diameter: dotBaseSize * 1.16,
  );
}

/// Renders a wide, architectural 3D Black-Hole Event Horizon with sweeping
/// gravitational accretion dot-matrix rings and curved geodesic wireframe spokes.
void drawBlackHoleMatrix(
  Canvas canvas,
  Size size, {
  required Offset center,
  required double outerRadius,
  required GameBackdropMotion motion,
  required Color rimColor,
  required Color accretionColor,
  int rings = 11,
  int spokes = 42,
  double tiltAngle = -0.32,
  double squashY = 0.42,
  double meshAlpha = 0.10,
  double dotAlpha = 0.40,
}) {
  if (outerRadius < 8 || rings < 2 || spokes < 6) return;

  final gyro = motion.gyroTilt;
  final wavePhase = motion.wavePhase;
  final waveEnergy = motion.waveEnergy;

  final dynTilt = tiltAngle + gyro.dx * 0.11 + motion.scrollTilt * 0.45;
  final dynSquash = (squashY + gyro.dy * 0.075).clamp(0.28, 0.58);
  final cosT = math.cos(dynTilt);
  final sinT = math.sin(dynTilt);

  final innerRadius = outerRadius * 0.25;
  final funnelDepth = outerRadius * 0.16;

  // 1. Subtle luminous light-prism orbital aura behind the accretion plane.
  canvas.drawCircle(
    center,
    outerRadius * 1.08,
    Paint()
      ..shader = ui.Gradient.radial(center, outerRadius * 1.08, [
        Colors.white.withValues(alpha: 0.52),
        rimColor.withValues(alpha: 0.075),
        accretionColor.withValues(alpha: 0.036),
        accretionColor.withValues(alpha: 0.0),
      ], const [0.0, 0.30, 0.62, 1.0]),
  );

  // 2. Polar 3D spacetime funnel coordinates with spiral twist & gyro waves.
  final total = rings * spokes;
  final px = Float32List(total);
  final py = Float32List(total);
  final ringNorms = Float32List(total);
  final frontWeights = Float32List(total);

  for (var ri = 0; ri < rings; ri++) {
    final rn = ri / (rings - 1); // 0 = event horizon edge, 1 = outer spacetime
    final rDist = innerRadius + (outerRadius - innerRadius) * math.pow(rn, 1.42);
    final gravityDip = funnelDepth * math.pow(1.0 - rn, 2.2);

    for (var si = 0; si < spokes; si++) {
      final idx = ri * spokes + si;
      final theta =
          (si / spokes) * math.pi * 2.0 +
          rn * 0.65 +
          gyro.dx * 0.18 +
          motion.phaseProgress * 0.26;

      final waveRipple =
          math.sin(theta * 3.0 - wavePhase + rn * 5.2) *
          (3.6 + waveEnergy * 7.2) *
          (0.32 + rn * 0.68);

      final localX = math.cos(theta) * rDist;
      final localY =
          math.sin(theta) * rDist * dynSquash + gravityDip + waveRipple;

      px[idx] = center.dx + localX * cosT - localY * sinT;
      py[idx] = center.dy + localX * sinT + localY * cosT;
      ringNorms[idx] = rn;
      frontWeights[idx] = (math.sin(theta) * 0.5 + 0.5).clamp(0.0, 1.0);
    }
  }

  // 3. Curved concentric rings & spiral geodesic spokes.
  final innerMeshPath = Path();
  final outerMeshPath = Path();

  for (var ri = 0; ri < rings; ri++) {
    final target = ri < 5 ? innerMeshPath : outerMeshPath;
    final base = ri * spokes;
    target.moveTo(px[base], py[base]);
    for (var si = 1; si < spokes; si++) {
      target.lineTo(px[base + si], py[base + si]);
    }
    target.close();
  }

  for (var si = 0; si < spokes; si += 3) {
    final target = (si % 6 == 0) ? innerMeshPath : outerMeshPath;
    target.moveTo(px[si], py[si]);
    for (var ri = 1; ri < rings; ri++) {
      target.lineTo(px[ri * spokes + si], py[ri * spokes + si]);
    }
  }

  canvas.drawPath(
    outerMeshPath,
    Paint()
      ..color = rimColor.withValues(alpha: meshAlpha * 0.48)
      ..strokeWidth = 0.55
      ..style = PaintingStyle.stroke,
  );
  canvas.drawPath(
    innerMeshPath,
    Paint()
      ..color = Color.lerp(rimColor, accretionColor, 0.40)!.withValues(
        alpha: meshAlpha,
      )
      ..strokeWidth = 0.68
      ..style = PaintingStyle.stroke,
  );

  // 4. Feathered luminous pearl-mist core (clean daylight orbital vortex).
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(dynTilt);
  final horizonCenter = Offset(0, funnelDepth * 0.35);
  final horizonRx = innerRadius * 1.12;
  final horizonRy = innerRadius * (0.50 + dynSquash * 0.34);

  canvas.drawOval(
    Rect.fromCenter(
      center: horizonCenter,
      width: horizonRx * 2.25,
      height: horizonRy * 2.25,
    ),
    Paint()
      ..shader = ui.Gradient.radial(
        horizonCenter,
        horizonRx * 1.15,
        [
          Colors.white.withValues(alpha: 0.88),
          OriginColors.bg.withValues(alpha: 0.72),
          rimColor.withValues(alpha: 0.08),
          rimColor.withValues(alpha: 0.0),
        ],
        const [0.0, 0.56, 0.82, 1.0],
      ),
  );

  // Whisper-thin asymmetric prism lensing arc on the horizon rim.
  canvas.drawArc(
    Rect.fromCenter(
      center: horizonCenter,
      width: horizonRx * 1.96,
      height: horizonRy * 1.96,
    ),
    math.pi * 1.10,
    math.pi * 0.86,
    false,
    Paint()
      ..color = rimColor.withValues(alpha: 0.24)
      ..strokeWidth = 1.15
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4)
      ..style = PaintingStyle.stroke,
  );
  canvas.drawArc(
    Rect.fromCenter(
      center: horizonCenter,
      width: horizonRx * 2.04,
      height: horizonRy * 2.04,
    ),
    math.pi * 0.10,
    math.pi * 0.82,
    false,
    Paint()
      ..color = accretionColor.withValues(alpha: 0.16)
      ..strokeWidth = 0.95
      ..style = PaintingStyle.stroke,
  );
  canvas.restore();

  // 5. Batched accretion dot matrix around the black hole.
  final rimDots = <double>[];
  final accretionDots = <double>[];
  final outerDots = <double>[];

  for (var i = 0; i < total; i++) {
    final rn = ringNorms[i];
    final fw = frontWeights[i];
    if (rn < 0.26 && fw > 0.30) {
      rimDots
        ..add(px[i])
        ..add(py[i]);
    } else if (rn < 0.64) {
      accretionDots
        ..add(px[i])
        ..add(py[i]);
    } else {
      outerDots
        ..add(px[i])
        ..add(py[i]);
    }
  }

  _drawRawDotBatch(
    canvas,
    outerDots,
    color: rimColor.withValues(alpha: dotAlpha * 0.28),
    diameter: 1.35,
  );
  _drawRawDotBatch(
    canvas,
    accretionDots,
    color: Color.lerp(accretionColor, rimColor, 0.45)!.withValues(
      alpha: dotAlpha * 0.44,
    ),
    diameter: 1.55,
  );
  _drawRawDotBatch(
    canvas,
    rimDots,
    color: rimColor.withValues(alpha: dotAlpha * 0.62),
    diameter: 1.78,
  );
}

/// Renders an understated 3D tilted orbital dot-matrix ring halo (used in
/// Profile for spatial depth without visual noise).
void drawOrbitalDotHalo(
  Canvas canvas, {
  required Offset center,
  required double radius,
  required GameBackdropMotion motion,
  required Color primaryColor,
  required Color secondaryColor,
  int ringCount = 6,
  int dotsPerRing = 44,
  double tiltAngle = -0.26,
  double squashY = 0.36,
  double meshAlpha = 0.085,
  double dotAlpha = 0.32,
}) {
  final gyro = motion.gyroTilt;
  final wavePhase = motion.wavePhase;
  final waveEnergy = motion.waveEnergy;
  final dynTilt = tiltAngle + gyro.dx * 0.09 + motion.scrollTilt * 0.35;
  final dynSquash = (squashY + gyro.dy * 0.06).clamp(0.24, 0.54);
  final cosT = math.cos(dynTilt);
  final sinT = math.sin(dynTilt);

  final ringPath = Path();
  final frontDots = <double>[];
  final backDots = <double>[];

  for (var r = 0; r < ringCount; r++) {
    final rn = ringCount == 1 ? 0.5 : r / (ringCount - 1);
    final rad = radius * (0.42 + rn * 0.58);
    for (var i = 0; i < dotsPerRing; i++) {
      final theta = (i / dotsPerRing) * math.pi * 2.0 + rn * 0.22;
      final wave =
          math.sin(theta * 2.0 - wavePhase + rn * 3.8) *
          (2.6 + waveEnergy * 5.6);
      final lx = math.cos(theta) * rad;
      final ly = math.sin(theta) * rad * dynSquash + wave;
      final x = center.dx + lx * cosT - ly * sinT;
      final y = center.dy + lx * sinT + ly * cosT;

      if (i == 0) {
        ringPath.moveTo(x, y);
      } else {
        ringPath.lineTo(x, y);
      }

      if (math.sin(theta) > -0.15) {
        frontDots
          ..add(x)
          ..add(y);
      } else {
        backDots
          ..add(x)
          ..add(y);
      }
    }
    ringPath.close();
  }

  canvas.drawPath(
    ringPath,
    Paint()
      ..color = primaryColor.withValues(alpha: meshAlpha)
      ..strokeWidth = 0.62
      ..style = PaintingStyle.stroke,
  );
  _drawRawDotBatch(
    canvas,
    backDots,
    color: secondaryColor.withValues(alpha: dotAlpha * 0.48),
    diameter: 1.35,
  );
  _drawRawDotBatch(
    canvas,
    frontDots,
    color: primaryColor.withValues(alpha: dotAlpha),
    diameter: 1.65,
  );
}

/// Soft light reading veil that keeps the center content column calm and
/// prevents any background geometry from distracting from cards or text.
void drawSoftReadingMask(
  Canvas canvas,
  Size size, {
  double centerAlpha = 0.22,
  double edgeAlpha = 0.24,
}) {
  final rect = Offset.zero & size;
  final center = Offset(size.width * 0.5, size.height * 0.46);
  final radius = size.longestSide * 0.58;
  final bgTransparent = OriginColors.bg.withValues(alpha: 0.0);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.radial(center, radius, [
        OriginColors.bg.withValues(alpha: (centerAlpha * 1.15).clamp(0.0, 0.42)),
        bgTransparent,
      ], const [0.0, 1.0]),
  );

  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        [
          const Color(0xFFFBFCFE).withValues(
            alpha: (edgeAlpha * 0.95).clamp(0.0, 0.36),
          ),
          const Color(0x00FBFCFE),
          bgTransparent,
          OriginColors.bg.withValues(
            alpha: (edgeAlpha * 1.05).clamp(0.0, 0.38),
          ),
        ],
        const [0.0, 0.14, 0.85, 1.0],
      ),
  );
}

/// Ultra-subtle expanding wave ripple on touch.
void drawSubtlePointerRipple(
  Canvas canvas,
  Size size, {
  required Offset? pointerNorm,
  required double impulse,
  required double phase,
  required Color color,
}) {
  if (pointerNorm == null || impulse <= 0.004) return;
  final center = Offset(
    size.width * (0.5 + pointerNorm.dx * 0.5),
    size.height * (0.5 + pointerNorm.dy * 0.5),
  );
  final glowRadius = 72.0 + phase * 44.0;
  canvas.drawCircle(
    center,
    glowRadius,
    Paint()
      ..shader = ui.Gradient.radial(center, glowRadius, [
        color.withValues(alpha: 0.045 * impulse),
        color.withValues(alpha: 0.0),
      ], const [0.0, 1.0]),
  );

  final ringRadius = 16.0 + phase * 34.0;
  canvas.drawCircle(
    center,
    ringRadius,
    Paint()
      ..color = color.withValues(alpha: 0.095 * impulse)
      ..strokeWidth = 0.90
      ..style = PaintingStyle.stroke,
  );
}

void _drawRawDotBatch(
  Canvas canvas,
  List<double> coords, {
  required Color color,
  required double diameter,
}) {
  if (coords.isEmpty) return;
  final points = Float32List.fromList(coords);
  canvas.drawRawPoints(
    ui.PointMode.points,
    points,
    Paint()
      ..color = color
      ..strokeWidth = diameter
      ..strokeCap = StrokeCap.round,
  );
}
