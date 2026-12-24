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
    this.retryAfterSeconds,
    this.requestId,
    this.retryable = false,
  });

  final String message;
  final ApiErrorKind kind;
  final Object? code;
  final int? status;
  final int? retryAfterSeconds;
  final String? requestId;
  final bool retryable;

  bool get isUnauthorized => kind == ApiErrorKind.unauthorized;

  @override
  String toString() => message;
}

class AuthPuzzleRequired extends ApiError {
  AuthPuzzleRequired(this.question)
    : super('请完成滑块验证', kind: ApiErrorKind.business, status: 428, code: 428);
  final Map<String, dynamic> question;
}
