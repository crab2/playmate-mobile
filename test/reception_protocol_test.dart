import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/http_transport.dart';
import 'package:origin_club/core/api/session_store.dart';
import 'package:origin_club/core/config/app_config.dart';
import 'package:origin_club/features/orders/room_repository.dart';
import 'package:origin_club/features/reception/reception_repository.dart';

class _Session extends SessionStore {
  @override
  SessionTokens tokens = SessionTokens(
    accessToken: 'original',
    refreshToken: 'refresh',
  );
  @override
  String get accessToken => tokens.accessToken;
  @override
  Future<void> save(SessionTokens value, {bool rotating = false}) async =>
      tokens = value;
}

void main() {
  test('接待读写和消息使用实际 Dio 协议头，续期重发保留原请求号，目录不携带接待协议', () async {
    final dio = Dio(BaseOptions(responseType: ResponseType.plain));
    addTearDown(() => dio.close(force: true));
    final calls = <RequestOptions>[];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          calls.add(request);
          final path = request.uri.path;
          final headers = {
            for (final e in request.headers.entries)
              e.key.toLowerCase(): e.value,
          };
          var code = 0;
          var status = 200;
          Object? data;
          if (path.endsWith('/cs-profile/page')) {
            data = {'list': [], 'total': 0};
          } else if (path.endsWith('/auth/refresh-token')) {
            data = {'accessToken': 'renewed', 'refreshToken': 'refresh'};
          } else if (headers['x-reception-request-version'] != '1') {
            code = 409;
          } else if (path.endsWith('/consultation/start')) {
            if (headers['authorization'] == 'Bearer original') {
              status = 401;
            } else {
              data = {'roomId': '101'};
            }
          } else if (path.endsWith('/messages/send')) {
            data = {...jsonDecode(request.data as String) as Map, 'id': '45'};
          } else if (path.endsWith('/reception-state') ||
              path.endsWith('/cancel')) {
            data = {
              'receptionRequestVersion': 1,
              'receptionRequest': {
                'roomId': '101',
                'id': '15',
                'version': 2,
                'status': 3,
              },
            };
          } else if (path.endsWith('/switch')) {
            data = {
              'sourceRoomId': '101',
              'roomId': '102',
              'request': {'roomId': '102', 'id': '16'},
            };
          }
          handler.resolve(
            Response<String>(
              requestOptions: request,
              statusCode: status,
              data: jsonEncode({
                'code': code,
                'msg': code == 409 ? '客户端版本不支持新的客服接待，请升级客户端' : '',
                'data': data,
              }),
            ),
          );
        },
      ),
    );
    const config = AppConfig(
      apiBaseUrl: 'https://club.invalid/api/',
      tenantCode: 'CJZQ',
      clientVersion: '1.0.0',
      requestTimeout: Duration(seconds: 5),
    );
    final api = ApiClient(
      DioHttpTransport(config: config, session: _Session(), dio: dio),
    );
    final reception = ReceptionRepository(api, 'CJZQ');
    const pending = (id: '15', version: 1);
    await reception.agents(1);
    expect(await reception.current(), isNull);
    expect(await reception.start('5', 'original-start'), '101');
    expect(
      await reception.consultService(
        context: {'scene': 1, 'productId': '9'},
        requestNo: 'product-start',
      ),
      '101',
    );
    await reception.roomState('101');
    await reception.cancelWaiting('101', pending);
    await reception.cancelWaiting('101', (id: 'old-session', version: null));
    expect(calls.last.uri.path, endsWith('/work-sessions/cancel'));
    expect(jsonDecode(calls.last.data as String), {
      'roomId': '101',
      'expectedSessionId': 'old-session',
    });
    expect(await reception.switchWaiting('101', pending, '6'), '102');
    final message = await RoomRepository(
      api,
    ).sendMessage(chatRoomId: '201', content: '想找双排', clientMessageId: 'm1');
    expect(message.roomId, '201');
    final messageBody = jsonDecode(calls.last.data as String);
    expect(messageBody, containsPair('receptionRequestVersion', 1));
    expect(messageBody, containsPair('clientMessageId', 'm1'));
    expect(
      calls
          .where((r) => r.uri.path.endsWith('/consultation/start'))
          .map((r) => jsonDecode(r.data as String)['requestNo']),
      ['original-start', 'original-start', 'product-start'],
    );
    for (final call in calls) {
      final headers = {
        for (final e in call.headers.entries) e.key.toLowerCase(): e.value,
      };
      expect(headers['x-client-version'], config.clientVersion);
      if (call.uri.path.endsWith('/cs-profile/page') ||
          call.uri.path.endsWith('/auth/refresh-token')) {
        expect(headers.containsKey('x-reception-request-version'), isFalse);
      }
    }
  });
}
