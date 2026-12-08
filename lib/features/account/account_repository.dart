import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/json_codec.dart';
import 'account_models.dart';

class AccountRepository {
  AccountRepository(this._api);

  final ApiClient _api;

  Future<AccountProfile> me() async =>
      _profile(await _api.get<dynamic>('/client/account/user/me'));

  Future<AccountProfile> updateProfile(Map<String, dynamic> changes) async =>
      _profile(
        await _api.put<dynamic>('/client/account/user/update', body: changes),
      );

  AccountProfile _profile(dynamic value) {
    final json = asJsonMap(value);
    if (asId(json['id']).isEmpty) {
      throw const ApiError('未取得本人资料，请重新读取', kind: ApiErrorKind.protocol);
    }
    return AccountProfile(
      id: asId(json['id']),
      mobile: asString(json['mobile']),
      nickname: asString(json['nickname']),
      avatarUrl: asString(json['avatar']),
      realname: asInt(json['isRealname']) == 1,
      playmate: asInt(json['isPlaymate']) == 1,
      sex: switch (asInt(json['sex'])) {
        1 => 1,
        2 => 2,
        _ => 0,
      },
      birthday: asString(json['birthday']),
      favoriteGames: [
        if (json['favoriteGames'] case final List games)
          for (final game in games.whereType<Map>())
            if (asString(game['name'], asString(game['code'])).isNotEmpty)
              asString(game['name'], asString(game['code'])),
      ],
      bio: asString(json['bio']),
      city: asString(json['city']),
    );
  }

  Future<RealnameSummary> realname() async {
    final json = asJsonMap(
      await _api.get<dynamic>('/client/account/realname/me'),
    );
    final code = asInt(json['verifyStatus']);
    return RealnameSummary(
      status: switch (code) {
        2 => RealnameStatus.verified,
        3 => RealnameStatus.failed,
        _ => RealnameStatus.unverified,
      },
      realNameMasked: asString(json['realNameMasked']),
      idCardNoMasked: asString(json['idCardNoMasked']),
      verifyRemark: asString(json['verifyRemark']),
    );
  }

  Future<PlaymateApplicationSummary> playmateApplication() async {
    final json = asJsonMap(
      await _api.get<dynamic>('/client/account/playmate-application/get'),
    );
    final profileId = asId(json['playmateProfileId']);
    return PlaymateApplicationSummary(
      status: asInt(json['status']),
      applicationNo: asString(json['applicationNo']),
      auditRemark: asString(json['auditRemark']),
      playmateProfileId: profileId.isEmpty ? null : profileId,
    );
  }
}
