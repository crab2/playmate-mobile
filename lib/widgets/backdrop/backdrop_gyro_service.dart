import 'dart:async';

import 'package:flutter/foundation.dart';

import 'backdrop_gyro_sample.dart';
import 'backdrop_gyro_source_stub.dart'
    if (dart.library.js_interop) 'backdrop_gyro_source_web.dart'
    if (dart.library.io) 'backdrop_gyro_source_io.dart' as platform;

export 'backdrop_gyro_sample.dart';

/// Shared ref-counted gyroscope broadcast stream for all active backdrops.
/// Automatically starts/stops hardware sensor listeners based on subscribers.
class BackdropGyroService {
  BackdropGyroService._();

  static final BackdropGyroService instance = BackdropGyroService._();

  StreamController<BackdropGyroSample>? _controller;
  StreamSubscription<BackdropGyroSample>? _platformSub;
  int _listenerCount = 0;

  Stream<BackdropGyroSample> get stream {
    _controller ??= StreamController<BackdropGyroSample>.broadcast(
      onListen: _handleListen,
      onCancel: _handleCancel,
    );
    return _controller!.stream;
  }

  void _handleListen() {
    _listenerCount++;
    if (_listenerCount == 1) {
      _platformSub = platform.createPlatformGyroStream().listen(
        (sample) {
          final controller = _controller;
          if (controller != null && !controller.isClosed) {
            controller.add(sample);
          }
        },
        onError: (_) {},
      );
    }
  }

  void _handleCancel() {
    _listenerCount = (_listenerCount - 1).clamp(0, 1000);
    if (_listenerCount == 0) {
      _platformSub?.cancel();
      _platformSub = null;
    }
  }

  /// Injects a synthetic gyroscope sample in tests or preview harnesses.
  @visibleForTesting
  void debugEmitSample(BackdropGyroSample sample) {
    final controller = _controller;
    if (controller != null && !controller.isClosed && controller.hasListener) {
      controller.add(sample);
    }
  }
}
