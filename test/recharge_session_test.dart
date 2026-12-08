import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/api/http_transport.dart';
import 'package:origin_club/core/api/session_store.dart';
import 'package:origin_club/core/config/app_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final switchDuringRefresh in [false, true]) {
    test(
      '账号切换阻止旧支付请求被重发（${switchDuringRefresh ? '正在刷新令牌' : '仍在请求'}）',
      () async {
        FlutterSecureStorage.setMockInitialValues({});
        final session = SessionStore();
        await session.save(
          const SessionTokens(accessToken: 'old', refreshToken: 'old-refresh'),
        );
        final waiting = Completer<void>();
        final deliver = Completer<void>();
        final calls = <RequestOptions>[];
        final dio = Dio(BaseOptions(responseType: ResponseType.plain));
        addTearDown(() => dio.close(force: true));
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) async {
              calls.add(request);
              final refresh = request.uri.path.endsWith('/auth/refresh-token');
              if (!waiting.isCompleted && refresh == switchDuringRefresh) {
                waiting.complete();
                await deliver.future;
              }
              handler.resolve(
                Response<String>(
                  requestOptions: request,
                  statusCode: refresh ? 200 : 401,
                  data: refresh
                      ? jsonEncode({
                          'code': 0,
                          'data': {
                            'accessToken': 'old-rotated',
                            'refreshToken': 'old-rotated-refresh',
                          },
                        })
                      : null,
                ),
              );
            },
          ),
        );
        final client = ApiClient(
          DioHttpTransport(
            config: AppConfig.current,
            session: session,
            dio: dio,
          ),
        );
        final result = expectLater(
          client.post<dynamic>(
            '/client/payment/recharge/create',
            body: {'requestNo': 'pay-1'},
          ),
          throwsA(
            isA<ApiError>().having(
              (error) => error.kind,
              'kind',
              ApiErrorKind.unauthorized,
            ),
          ),
        );
        await waiting.future;
        await session.save(
          const SessionTokens(accessToken: 'new', refreshToken: 'new-refresh'),
        );
        deliver.complete();
        await result;
        expect(
          calls.where((r) => r.uri.path.endsWith('/recharge/create')),
          hasLength(1),
        );
        expect(calls.first.headers['authorization'], 'Bearer old');
        expect(calls.length, switchDuringRefresh ? 2 : 1);
        expect(session.accessToken, 'new');
      },
    );
  }
}
