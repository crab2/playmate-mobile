enum ApiErrorKind {
  business,
  unauthorized,
  forbidden,
  network,
  timeout,
  configuration,
  protocol,
}

class ApiError implements Exception {
  const ApiError(
    this.message, {
    required this.kind,
    this.code,
    this.status,
    this.requestId,
    this.retryable = false,
  });

  final String message;
  final ApiErrorKind kind;
  final Object? code;
  final int? status;
  final String? requestId;
  final bool retryable;

  bool get isUnauthorized => kind == ApiErrorKind.unauthorized;

  @override
  String toString() => message;
}
