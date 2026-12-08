import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/api/http_transport.dart';
import 'package:origin_club/core/api/json_codec.dart';

class _StubTransport implements HttpTransport {
  _StubTransport(this.body, {this.status = 200});

  final dynamic body;
  final int status;

  @override
  Future<HttpResponse> request({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Object? body,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) async {
    return HttpResponse(status: status, body: this.body);
  }
}

void main() {
  test('雪花 ID 与数字按字符串/整数安全解析', () {
    expect(asId('1938475629384756293'), '1938475629384756293');
    expect(asInt('3480'), 3480);
    expect(asDouble('4.92'), 4.92);
  });

  test('ApiClient 解包 CommonResult 成功数据', () async {
    final client = ApiClient(
      _StubTransport({
        'code': 0,
        'msg': '',
        'data': {'id': '1', 'nickname': '阿杰'},
      }),
    );
    final data = await client.get<Map<String, dynamic>>('/client/auth/me');
    expect(data['nickname'], '阿杰');
  });

  test('ApiClient 把非 0 code 映射为业务错误', () async {
    final client = ApiClient(
      _StubTransport({
        'code': 1002000006,
        'msg': '验证码无效',
        'data': null,
      }),
    );
    expect(
      () => client.post<dynamic>('/client/auth/register'),
      throwsA(
        isA<ApiError>().having((error) => error.message, 'message', '验证码无效'),
      ),
    );
  });

  test('ApiClient 把 401 映射为登录失效', () async {
    final client = ApiClient(_StubTransport(null, status: 401));
    expect(
      () => client.get<dynamic>('/client/auth/get-user-info'),
      throwsA(
        isA<ApiError>().having(
          (error) => error.kind,
          'kind',
          ApiErrorKind.unauthorized,
        ),
      ),
    );
  });
}
