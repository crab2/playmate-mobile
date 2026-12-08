import 'package:dio/dio.dart';

import '../config/app_config.dart';
import 'http_client_setup_stub.dart'
    if (dart.library.io) 'http_client_setup_io.dart' as impl;

void configureDioClient(Dio dio, AppConfig config) {
  impl.configureDioClient(dio, config);
}
