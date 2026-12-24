import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import 'api_error.dart';
import 'http_client_setup.dart';
import 'session_store.dart';

class UploadCancelToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final callbacks = List<void Function()>.of(_listeners);
    _listeners.clear();
    for (final callback in callbacks) {
      callback();
    }
  }

  void Function() addListener(void Function() listener) {
    if (_cancelled) {
      listener();
      return () {};
    }
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }
}

class MultipartFileUpload {
  const MultipartFileUpload({
    required this.fieldName,
    required this.fileName,
    required this.mimeType,
    required this.bytes,
    this.fields = const {},
    this.onProgress,
    this.cancelToken,
  });

  final String fieldName;
  final String fileName;
  final String mimeType;
  final Uint8List bytes;
  final Map<String, String> fields;
  final void Function(int percent)? onProgress;
  final UploadCancelToken? cancelToken;
}

class HttpResponse {
  const HttpResponse({
    required this.status,
    required this.body,
    this.requestId,
  });

  final int status;
  final dynamic body;
  final String? requestId;
}

class HttpRequestOptions {
  const HttpRequestOptions({
    this.auth = true,
    this.captureSession = false,
    this.authProof,
    this.receptionRequestVersion,
    this.timeout,
  });

  final bool auth;
  final bool captureSession;
  final String? authProof;
  final int? receptionRequestVersion;
  final Duration? timeout;
}

const receptionProtocolVersion = 1;
const receptionRequestOptions = HttpRequestOptions(
  receptionRequestVersion: receptionProtocolVersion,
);

abstract class HttpTransport {
  Future<HttpResponse> request({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Object? body,
    HttpRequestOptions options = const HttpRequestOptions(),
  });
}

class DioHttpTransport implements HttpTransport {
  DioHttpTransport({
    required AppConfig config,
    required SessionStore session,
    Dio? dio,
  }) : _config = config,
       _session = session,
       _dio = dio ?? _createDio(config);

  static Dio _createDio(AppConfig config) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: config.requestTimeout,
        sendTimeout: config.requestTimeout,
        followRedirects: false,
        validateStatus: (_) => true,
        responseType: ResponseType.plain,
      ),
    );
    configureDioClient(dio, config);
    return dio;
  }

  static const _networkMessage = '网络异常，请检查您的网络';
  static const _sessionCapturePaths = {
    '/client/auth/login',
    '/client/auth/register',
  };
  static const _authContextBodyPaths = {
    '/client/auth/login',
    '/client/auth/register',
    '/client/auth/register-code/send',
    '/client/auth/reset-password-code/send',
    '/client/auth/reset-password',
  };
  static const _userInfoPaths = {
    '/client/auth/get-user-info',
    '/client/auth/me',
  };

  final AppConfig _config;
  final SessionStore _session;
  final Dio _dio;
  Future<bool>? _refreshing;
  int? _refreshingGeneration;

  @override
  Future<HttpResponse> request({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Object? body,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) async {
    final endpoint = path.split('?').first;
    if (endpoint == '/client/auth/refresh-token') {
      throw const ApiError(
        '刷新令牌由客户端统一处理',
        kind: ApiErrorKind.configuration,
        code: 'INVALID_REQUEST',
      );
    }
    final generation = _session.generation;
    final accessToken = _session.accessToken;
    try {
      var response = await _execute(
        method: method,
        path: path,
        query: query,
        body: body,
        options: options,
      );
      if (response.status == 401 &&
          options.auth &&
          generation == _session.generation) {
        // A request can retry after token rotation, within the same login only.
        final refreshed =
            _session.accessToken != accessToken ||
            await _refreshSession(generation);
        if (refreshed && generation == _session.generation) {
          response = await _execute(
            method: method,
            path: path,
            query: query,
            body: body,
            options: options,
          );
        }
      }
      if (_sessionCapturePaths.contains(endpoint)) {
        return await _captureSession(response);
      }
      if (_userInfoPaths.contains(endpoint)) {
        return _stripTenantContext(response);
      }
      return response;
    } finally {
      if (endpoint == '/client/auth/logout' &&
          generation == _session.generation) {
        await _session.clear();
      }
    }
  }

  Future<HttpResponse> _execute({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Object? body,
    required HttpRequestOptions options,
  }) async {
    final requestId = const Uuid().v4();
    final uri = _config
        .resolve(path)
        .replace(
          queryParameters: {
            ..._config.resolve(path).queryParameters,
            ..._stringifyQuery(query),
          },
        );
    final headers = <String, String>{
      'accept': 'application/json',
      'x-request-id': requestId,
      'x-client-version': _config.clientVersion,
      if (options.receptionRequestVersion case final version?)
        'X-Reception-Request-Version': version.toString(),
      if (options.authProof != null && _authContextBodyPaths.contains(path))
        'X-Auth-Proof': options.authProof!,
      'x-device-id': _session.deviceId,
      'x-tenant-code': _config.tenantCode,
    };
    if (options.auth && _session.accessToken != null) {
      headers['authorization'] = 'Bearer ${_session.accessToken}';
    }

    Object? encodedBody;
    MultipartFileUpload? multipart;
    if (body is MultipartFileUpload) {
      multipart = body;
      if (multipart.cancelToken?.isCancelled == true) {
        throw ApiError(
          '已取消上传',
          kind: ApiErrorKind.business,
          code: 'UPLOAD_CANCELLED',
          requestId: requestId,
        );
      }
      final mediaType = _parseMediaType(multipart.mimeType);
      encodedBody = FormData.fromMap({
        ...multipart.fields,
        multipart.fieldName: MultipartFile.fromBytes(
          multipart.bytes,
          filename: multipart.fileName,
          contentType: mediaType,
        ),
      });
    } else if (body != null) {
      headers['content-type'] = 'application/json';
      final endpoint = path.split('?').first;
      final payload = _authContextBodyPaths.contains(endpoint) && body is Map
          ? {
              ...Map<String, dynamic>.from(body),
              'tenantCode': _config.tenantCode,
              'deviceId': _session.deviceId,
              'clientVersion': _config.clientVersion,
            }
          : body;
      encodedBody = jsonEncode(payload);
    }

    final timeout =
        options.timeout ??
        (multipart != null
            ? const Duration(seconds: 120)
            : _config.requestTimeout);
    CancelToken? dioCancelToken;
    void Function()? removeCancelListener;
    if (multipart?.cancelToken case final uploadCancel?) {
      dioCancelToken = CancelToken();
      removeCancelListener = uploadCancel.addListener(() {
        if (!dioCancelToken!.isCancelled) {
          dioCancelToken.cancel('upload_cancelled');
        }
      });
    }

    final logUri = path == '/client/auth/refresh-token'
        ? '${uri.origin}${uri.path}'
        : uri.toString();
    try {
      debugPrint('[http] ${method.toUpperCase()} $logUri');
      final started = DateTime.now();
      final response = await _dio
          .request<String>(
            uri.toString(),
            data: encodedBody,
            cancelToken: dioCancelToken,
            onSendProgress: multipart?.onProgress == null
                ? null
                : (sent, total) {
                    if (total > 0) {
                      final percent = ((sent * 100) ~/ total).clamp(0, 99);
                      multipart!.onProgress!(percent);
                    }
                  },
            options: Options(
              method: method,
              headers: headers,
              sendTimeout: timeout,
              receiveTimeout: timeout,
            ),
          )
          .timeout(timeout);
      debugPrint(
        '[http] ${response.statusCode} $logUri '
        '${DateTime.now().difference(started).inMilliseconds}ms',
      );
      return HttpResponse(
        status: response.statusCode ?? 0,
        body: _parseBody(response.data),
        requestId: response.headers.value('x-request-id') ?? requestId,
      );
    } on TimeoutException {
      debugPrint('[http] TIMEOUT $logUri');
      throw ApiError(
        multipart != null ? '附件上传超时' : '网络请求超时',
        kind: ApiErrorKind.timeout,
        code: 'TIMEOUT',
        requestId: requestId,
        retryable: true,
      );
    } on DioException catch (error) {
      debugPrint('[http] FAIL $logUri ${error.type}');
      if (error.type == DioExceptionType.cancel) {
        throw ApiError(
          '已取消上传',
          kind: ApiErrorKind.business,
          code: 'UPLOAD_CANCELLED',
          requestId: requestId,
        );
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw ApiError(
          multipart != null ? '附件上传超时' : '网络请求超时',
          kind: ApiErrorKind.timeout,
          code: 'TIMEOUT',
          requestId: requestId,
          retryable: true,
        );
      }
      throw ApiError(
        multipart != null ? '附件上传失败，请检查网络' : _networkMessage,
        kind: ApiErrorKind.network,
        code: 'NETWORK_ERROR',
        requestId: requestId,
        retryable: true,
      );
    } finally {
      removeCancelListener?.call();
    }
  }

  DioMediaType? _parseMediaType(String mimeType) {
    final trimmed = mimeType.trim();
    if (trimmed.isEmpty) return null;
    try {
      return DioMediaType.parse(trimmed);
    } catch (_) {
      return null;
    }
  }

  Future<bool> _refreshSession(int generation) {
    final current = _session.tokens;
    if (current == null || current.refreshToken.isEmpty) {
      return Future.value(false);
    }
    if (_refreshingGeneration == generation && _refreshing != null) {
      return _refreshing!;
    }
    _refreshingGeneration = generation;
    return _refreshing = () async {
      try {
        final response = await _execute(
          method: 'POST',
          path: '/client/auth/refresh-token',
          query: {'refreshToken': current.refreshToken},
          options: const HttpRequestOptions(auth: false),
        );
        if (generation != _session.generation) return false;
        final body = response.body;
        if (response.status >= 400 ||
            body is! Map ||
            body['code'] != 0 ||
            body['data'] is! Map) {
          await _session.clear();
          return false;
        }
        final data = Map<String, dynamic>.from(body['data'] as Map);
        final access = data['accessToken']?.toString() ?? '';
        final refresh = data['refreshToken']?.toString() ?? '';
        if (access.isEmpty || refresh.isEmpty) {
          await _session.clear();
          return false;
        }
        await _session.save(
          SessionTokens(
            accessToken: access,
            refreshToken: refresh,
            expiresTime: data['expiresTime']?.toString(),
          ),
          rotating: true,
        );
        return true;
      } catch (_) {
        if (generation == _session.generation) await _session.clear();
        return false;
      } finally {
        if (_refreshingGeneration == generation) {
          _refreshing = null;
          _refreshingGeneration = null;
        }
      }
    }();
  }

  Future<HttpResponse> _captureSession(HttpResponse response) async {
    final body = response.body;
    if (body is! Map || body['code'] != 0 || body['data'] is! Map) {
      return response;
    }
    final data = Map<String, dynamic>.from(body['data'] as Map);
    final access = data.remove('accessToken')?.toString() ?? '';
    final refresh = data.remove('refreshToken')?.toString() ?? '';
    data.remove('tokenType');
    data.remove('tenantId');
    final expires = data.remove('expiresTime')?.toString();
    if (access.isNotEmpty && refresh.isNotEmpty) {
      await _session.save(
        SessionTokens(
          accessToken: access,
          refreshToken: refresh,
          expiresTime: expires,
        ),
      );
      data['sessionEstablished'] = true;
    }
    return HttpResponse(
      status: response.status,
      requestId: response.requestId,
      body: {...body, 'data': data},
    );
  }

  HttpResponse _stripTenantContext(HttpResponse response) {
    final body = response.body;
    if (body is! Map || body['data'] is! Map) return response;
    final data = Map<String, dynamic>.from(body['data'] as Map);
    data.remove('tenantId');
    data.remove('clubId');
    return HttpResponse(
      status: response.status,
      requestId: response.requestId,
      body: {...body, 'data': data},
    );
  }

  dynamic _parseBody(String? text) {
    if (text == null || text.isEmpty) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      throw const ApiError(
        '服务器响应格式不正确',
        kind: ApiErrorKind.protocol,
        code: 'INVALID_RESPONSE',
      );
    }
  }

  Map<String, dynamic> _stringifyQuery(Map<String, dynamic>? query) {
    if (query == null) return const {};
    final result = <String, dynamic>{};
    query.forEach((key, value) {
      if (value == null) return;
      result[key] = value is Iterable
          ? value.map((item) => item.toString()).toList()
          : value.toString();
    });
    return result;
  }
}
