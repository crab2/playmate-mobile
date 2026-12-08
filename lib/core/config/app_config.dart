class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    required this.tenantCode,
    required this.clientVersion,
    required this.requestTimeout,
  });

  final String apiBaseUrl;
  final String tenantCode;
  final String clientVersion;
  final Duration requestTimeout;

  static const current = AppConfig(
    apiBaseUrl: String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'https://pdev.storeteam.cn/api/',
    ),
    tenantCode: String.fromEnvironment('TENANT_CODE', defaultValue: 'CJZQ'),
    clientVersion: String.fromEnvironment(
      'CLIENT_VERSION',
      defaultValue: '1.0.0',
    ),
    requestTimeout: Duration(milliseconds: 15000),
  );

  Uri resolve(String path) {
    final base = apiBaseUrl.endsWith('/') ? apiBaseUrl : '$apiBaseUrl/';
    final relative = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse(base).resolve(relative);
  }
}
