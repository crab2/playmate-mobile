import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'backdrop_gyro_sample.dart';

/// Listens to mobile browser `deviceorientation` events on Flutter Web.
Stream<BackdropGyroSample> createPlatformGyroStream() {
  late StreamController<BackdropGyroSample> controller;
  JSFunction? orientationListener;

  var hasBaseline = false;
  var baselineBeta = 0.0;
  var baselineGamma = 0.0;
  var prevTiltX = 0.0;
  var prevTiltY = 0.0;
  var lastEmitMs = 0;

  controller = StreamController<BackdropGyroSample>(
    onListen: () {
      try {
        final windowObj = globalContext;
        if (!windowObj.has('addEventListener')) return;

        orientationListener = ((JSObject event) {
          final betaAny = event.getProperty('beta'.toJS);
          final gammaAny = event.getProperty('gamma'.toJS);
          if (betaAny == null ||
              gammaAny == null ||
              !betaAny.isA<JSNumber>() ||
              !gammaAny.isA<JSNumber>()) {
            return;
          }

          final now = DateTime.now().millisecondsSinceEpoch;
          if (now - lastEmitMs < 24) return;
          lastEmitMs = now;

          final beta = (betaAny as JSNumber).toDartDouble;
          final gamma = (gammaAny as JSNumber).toDartDouble;
          if (!beta.isFinite || !gamma.isFinite) return;

          if (!hasBaseline) {
            baselineBeta = beta;
            baselineGamma = gamma;
            hasBaseline = true;
            return;
          }

          baselineBeta += (beta - baselineBeta) * 0.015;
          baselineGamma += (gamma - baselineGamma) * 0.015;

          final tiltX = ((gamma - baselineGamma) / 32.0).clamp(-1.0, 1.0);
          final tiltY = ((beta - baselineBeta) / 32.0).clamp(-1.0, 1.0);
          final rateX = ((tiltX - prevTiltX) * 3.8).clamp(-1.0, 1.0);
          final rateY = ((tiltY - prevTiltY) * 3.8).clamp(-1.0, 1.0);
          prevTiltX = tiltX;
          prevTiltY = tiltY;

          if (!controller.isClosed) {
            controller.add(
              BackdropGyroSample(
                tiltX: tiltX,
                tiltY: tiltY,
                rateX: rateX,
                rateY: rateY,
              ),
            );
          }
        }).toJS;

        windowObj.callMethod(
          'addEventListener'.toJS,
          'deviceorientation'.toJS,
          orientationListener,
        );
      } catch (_) {
        // Ignore restricted or desktop browser environments without orientation APIs.
      }
    },
    onCancel: () {
      try {
        if (orientationListener != null &&
            globalContext.has('removeEventListener')) {
          globalContext.callMethod(
            'removeEventListener'.toJS,
            'deviceorientation'.toJS,
            orientationListener,
          );
        }
      } catch (_) {
        // Ignore cleanup errors.
      }
      orientationListener = null;
    },
  );

  return controller.stream;
}
