import 'dart:math' as math;

/// Normalized gyroscope & device-tilt telemetry driving subtle backdrop waves.
class BackdropGyroSample {
  const BackdropGyroSample({
    required this.tiltX,
    required this.tiltY,
    this.rateX = 0,
    this.rateY = 0,
  });

  /// Horizontal phone tilt in `-1.0..1.0` (roll relative to resting pose).
  final double tiltX;

  /// Vertical phone tilt in `-1.0..1.0` (pitch relative to resting pose).
  final double tiltY;

  /// Normalized horizontal angular velocity in `-1.0..1.0`.
  final double rateX;

  /// Normalized vertical angular velocity in `-1.0..1.0`.
  final double rateY;

  double get rateMagnitude =>
      math.sqrt(rateX * rateX + rateY * rateY).clamp(0.0, 1.4);

  double get tiltMagnitude =>
      math.sqrt(tiltX * tiltX + tiltY * tiltY).clamp(0.0, 1.4);
}
