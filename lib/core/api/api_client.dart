import 'api_error.dart';
import 'http_transport.dart';

class PageResult<T> {
  const PageResult({required this.list, required this.total});

  final List<T> list;
  final int total;
}

class ApiClient {
  const ApiClient(this._transport);

  final HttpTransport _transport;

  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) {
    return request<T>(
      method: 'GET',
      path: path,
      query: query,
      options: options,
    );
  }

  Future<T> post<T>(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) {
    return request<T>(
      method: 'POST',
      path: path,
      query: query,
      body: body,
      options: options,
    );
  }

  Future<T> put<T>(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) {
    return request<T>(
      method: 'PUT',
      path: path,
      query: query,
      body: body,
      options: options,
    );
  }

  Future<T> upload<T>(
    String path,
    MultipartFileUpload upload, {
    Map<String, dynamic>? query,
    HttpRequestOptions options = const HttpRequestOptions(
      timeout: Duration(seconds: 120),
    ),
  }) {
    return request<T>(
      method: 'POST',
      path: path,
      query: query,
      body: upload,
      options: options,
    );
  }

  Future<T> request<T>({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Object? body,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) async {
    final response = await _transport.request(
      method: method,
      path: path,
      query: query,
      body: body,
      options: options,
    );
    if (response.status == 401) {
      throw ApiError(
        '登录状态已失效，请重新登录',
        kind: ApiErrorKind.unauthorized,
        code: 401,
        status: 401,
        requestId: response.requestId,
      );
    }
    if (response.status == 403) {
      throw ApiError(
        '当前账号无权执行此操作',
        kind: ApiErrorKind.forbidden,
        code: 403,
        status: 403,
        requestId: response.requestId,
      );
    }
    final bodyJson = response.body;
    if (bodyJson is! Map ||
        bodyJson['code'] is! num ||
        !bodyJson.containsKey('data')) {
      throw ApiError(
        '服务器响应格式不正确',
        kind: ApiErrorKind.protocol,
        code: 'INVALID_COMMON_RESULT',
        status: response.status,
        requestId: response.requestId,
        retryable: (response.status) >= 500,
      );
    }
    final code = (bodyJson['code'] as num).toInt();
    if (response.status == 428 &&
        code == 428 &&
        path.startsWith('/client/auth/') &&
        bodyJson['data'] is Map) {
      throw AuthPuzzleRequired(
        Map<String, dynamic>.from(bodyJson['data'] as Map),
      );
    }
    if (code != 0) {
      throw ApiError(
        (bodyJson['msg']?.toString().trim().isNotEmpty ?? false)
            ? bodyJson['msg'].toString()
            : '业务操作失败',
        kind: ApiErrorKind.business,
        retryAfterSeconds: response.status == 429 && bodyJson['data'] is Map
            ? int.tryParse("${bodyJson['data']['retryAfterSeconds']}")
            : null,
        code: code,
        status: response.status,
        requestId: response.requestId,
      );
    }
    return bodyJson['data'] as T;
  }
}
