import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import 'backdrop_gyro_sample.dart';

const _gyroChannel = EventChannel('origin_club/backdrop_gyro');

/// Subscribes to native Android/iOS gyroscope telemetry via [EventChannel].
/// Returns an empty stream on desktop or during automated widget tests.
Stream<BackdropGyroSample> createPlatformGyroStream() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) {
    return const Stream<BackdropGyroSample>.empty();
  }
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const Stream<BackdropGyroSample>.empty();
  }

  late StreamController<BackdropGyroSample> controller;
  StreamSubscription<dynamic>? nativeSub;

  controller = StreamController<BackdropGyroSample>(
    onListen: () {
      try {
        nativeSub = _gyroChannel.receiveBroadcastStream().listen(
          (dynamic event) {
            final sample = _parseSample(event);
            if (sample != null && !controller.isClosed) {
              controller.add(sample);
            }
          },
          onError: (_) {
            // Silently ignore missing sensor / platform errors so UI stays calm.
          },
          cancelOnError: false,
        );
      } on MissingPluginException {
        // Native bridge unavailable on current platform/build.
      } on PlatformException {
        // Sensor hardware unavailable or restricted.
      }
    },
    onCancel: () async {
      await nativeSub?.cancel();
      nativeSub = null;
    },
  );
  return controller.stream;
}

BackdropGyroSample? _parseSample(dynamic raw) {
  if (raw is List && raw.length >= 2) {
    final tx = (raw[0] as num?)?.toDouble() ?? 0.0;
    final ty = (raw[1] as num?)?.toDouble() ?? 0.0;
    final rx = raw.length > 2 ? ((raw[2] as num?)?.toDouble() ?? 0.0) : 0.0;
    final ry = raw.length > 3 ? ((raw[3] as num?)?.toDouble() ?? 0.0) : 0.0;
    if (!tx.isFinite || !ty.isFinite || !rx.isFinite || !ry.isFinite) {
      return null;
    }
    return BackdropGyroSample(
      tiltX: tx.clamp(-1.0, 1.0),
      tiltY: ty.clamp(-1.0, 1.0),
      rateX: rx.clamp(-1.0, 1.0),
      rateY: ry.clamp(-1.0, 1.0),
    );
  }
  return null;
}
