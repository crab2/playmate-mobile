import 'backdrop_gyro_sample.dart';

/// Fallback stub for platforms without native or browser orientation sensors.
Stream<BackdropGyroSample> createPlatformGyroStream() =>
    const Stream<BackdropGyroSample>.empty();
