import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

void configureDioClient(Dio dio, AppConfig config) {
  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      client.idleTimeout = config.requestTimeout;
      if (kDebugMode) {
        // Windows Android emulators often inherit a host proxy that the
        // guest cannot reach, so the first HTTPS call never completes.
        client.findProxy = (_) => 'DIRECT';
      }
      return client;
    },
  );
}
