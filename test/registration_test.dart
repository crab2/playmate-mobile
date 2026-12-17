import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/api/http_transport.dart';
import 'package:origin_club/core/api/session_store.dart';
import 'package:origin_club/features/auth/auth_models.dart';
import 'package:origin_club/features/auth/auth_repository.dart';

class _Transport implements HttpTransport {
  String privacyVersion = 'p2';
  Object? submitted;
  @override
  Future<HttpResponse> request({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Object? body,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) async {
    expect(options.auth, false);
    if (method == 'POST') {
      expect(path, '/client/auth/register');
      submitted = body;
      return HttpResponse(
        status: 200,
        body: {'code': 1002091102, 'msg': 'updated', 'data': null},
      );
    }
    expect(query, {'tenantCode': 'club'});
    expect(
      path,
      anyOf('/client/club/agreements/USER', '/client/club/agreements/PRIVACY'),
    );
    final type = path.split('/').last;
    return HttpResponse(
      status: 200,
      body: {
        'code': 0,
        'data': {
          'type': type,
          'version': type == 'USER' ? 'u1' : privacyVersion,
          'contentHtml': '<p>A &amp; B</p><p>C</p>',
        },
      },
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'registration sends the displayed versions and surfaces stale consent',
    () async {
      final transport = _Transport();
      final auth = AuthRepository(ApiClient(transport), SessionStore());
      final docs = await auth.registrationAgreements('club');
      expect(docs.user.text, 'A & B\nC');
      await expectLater(
        auth.register(
          RegisterCommand(
            mobile: '13800000000',
            password: 'abc12345',
            confirmPassword: 'abc12345',
            sendToken: 'token',
            verificationCode: '123456',
            requestNo: 'req',
            agreementAccepted: true,
            agreements: docs,
          ),
        ),
        throwsA(
          isA<ApiError>().having(
            (e) => e.code.toString(),
            'code',
            '1002091102',
          ),
        ),
      );
      expect(transport.submitted, containsPair('agreementAccepted', true));
      expect(transport.submitted, containsPair('agreementVersion', 'u1'));
      expect(transport.submitted, containsPair('privacyVersion', 'p2'));
    },
  );
  test('missing privacy version prevents consent', () async {
    final auth = AuthRepository(
      ApiClient(_Transport()..privacyVersion = ''),
      SessionStore(),
    );
    await expectLater(
      auth.registrationAgreements('club'),
      throwsA(isA<ParallelWaitError>()),
    );
  });
}
