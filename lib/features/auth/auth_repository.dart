import 'package:html/dom.dart' show Text;
import 'package:html/parser.dart' show parseFragment;

import '../../core/api/api_client.dart';
import '../../core/api/http_transport.dart';
import '../../core/api/json_codec.dart';
import '../../core/api/session_store.dart';
import 'auth_models.dart';

class AuthRepository {
  AuthRepository(this._api, this._session);

  final ApiClient _api;
  final SessionStore _session;

  Future<AuthenticatedAccount> login(LoginCommand command) async {
    final dto = await _api.post<dynamic>(
      '/client/auth/login',
      body: {'mobile': command.mobile, 'password': command.password},
      options: const HttpRequestOptions(auth: false, captureSession: true),
    );
    return _authenticated(asJsonMap(dto));
  }

  Future<RegisterCodeDelivery> sendRegisterCode(
    SendRegisterCodeCommand command,
  ) async {
    final dto = await _api.post<dynamic>(
      '/client/auth/register-code/send',
      body: {'mobile': command.mobile},
      options: const HttpRequestOptions(auth: false),
    );
    final json = asJsonMap(dto);
    return RegisterCodeDelivery(
      sendToken: asString(json['sendToken']),
      expiresInSeconds: asInt(json['expiresInSeconds'], 300),
      retryAfterSeconds: asInt(json['retryAfterSeconds'], 60),
    );
  }

  Future<RegistrationAgreements> registrationAgreements(
    String tenantCode,
  ) async {
    Future<RegistrationDocument> load(String type) async {
      final json = asJsonMap(
        await _api.get<dynamic>(
          '/client/club/agreements/$type',
          query: {'tenantCode': tenantCode},
          options: const HttpRequestOptions(auth: false),
        ),
      );
      final version = asString(json['version']).trim();
      final fragment = parseFragment(asString(json['contentHtml']));
      for (final element in fragment.querySelectorAll('script,style')) {
        element.remove();
      }
      for (final element in fragment.querySelectorAll(
        'p,div,br,li,h1,h2,h3,h4,h5,h6,tr',
      )) {
        element.nodes.add(Text('\n'));
      }
      final text = (fragment.text ?? '').trim();
      if (json['type'] != type || version.isEmpty || text.isEmpty) {
        throw const FormatException('协议数据不完整');
      }
      return (version: version, text: text);
    }

    final (user, privacy) = await (load('USER'), load('PRIVACY')).wait;
    return (user: user, privacy: privacy);
  }

  Future<AuthenticatedAccount> register(RegisterCommand command) async {
    final dto = await _api.post<dynamic>(
      '/client/auth/register',
      body: {
        'mobile': command.mobile,
        'password': command.password,
        'confirmPassword': command.confirmPassword,
        'sendToken': command.sendToken,
        'verificationCode': command.verificationCode,
        'requestNo': command.requestNo,
        'agreementAccepted': command.agreementAccepted,
        'agreementVersion': command.agreements.user.version,
        'privacyVersion': command.agreements.privacy.version,
      },
      options: const HttpRequestOptions(auth: false, captureSession: true),
    );
    return _authenticated(asJsonMap(dto));
  }

  Future<void> resetPassword(ResetPasswordCommand command) async {
    await _api.post<dynamic>(
      '/client/auth/reset-password',
      body: {
        'mobile': command.mobile,
        'password': command.password,
        'confirmPassword': command.confirmPassword,
        'verificationCode': command.verificationCode,
        'requestNo': command.requestNo,
        if (command.sendToken != null) 'sendToken': command.sendToken,
      },
      options: const HttpRequestOptions(auth: false),
    );
  }

  Future<CurrentAccount> currentUser() async {
    final dto = await _api.get<dynamic>('/client/auth/get-user-info');
    final json = asJsonMap(dto);
    final codes = asStringList(
      json['identityCodes'],
    ).where((code) => code == 'PLAYER' || code == 'PLAYMATE').toList();
    return CurrentAccount(
      id: asId(json['id']),
      mobile: asString(json['mobile']),
      identityCodes: codes,
      nickname: asString(json['nickname']),
      avatarUrl: asString(json['avatar']),
      sex: json['sex'] is num ? (json['sex'] as num).toInt() : null,
      enabled: asInt(json['isAble'], 1) == 1,
      realname: asInt(json['isRealname']) == 1,
      playmate: asInt(json['isPlaymate']) == 1 || codes.contains('PLAYMATE'),
      playmateProfileId: asId(json['playmateProfileId']).isEmpty
          ? null
          : asId(json['playmateProfileId']),
    );
  }

  bool get hasSession => _session.hasSession;

  Future<void> logout() async {
    try {
      await _api.post<dynamic>('/client/auth/logout');
    } finally {
      await _session.clear();
    }
  }

  Future<void> clearSession() => _session.clear();

  AuthenticatedAccount _authenticated(Map<String, dynamic> dto) {
    return AuthenticatedAccount(
      userId: asId(dto['userId']),
      identityCodes: asStringList(
        dto['identityCodes'],
      ).where((code) => code == 'PLAYER' || code == 'PLAYMATE').toList(),
    );
  }
}
