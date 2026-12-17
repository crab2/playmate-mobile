import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/http_transport.dart';
import '../../core/api/json_codec.dart';
import 'account_models.dart';

class AccountRepository {
  AccountRepository(this._api);

  final ApiClient _api;

  Future<AccountProfile> me() async =>
      _profile(await _api.get<dynamic>('/client/account/user/me'));

  Future<AccountProfile> updateProfile(Map<String, dynamic> changes) async {
    final avatar = changes['avatar'];
    if (avatar is String &&
        (avatar.startsWith('data:') || avatar.startsWith('blob:'))) {
      throw const ApiError('头像尚未上传完成，请重新选择图片后再保存', kind: ApiErrorKind.business);
    }
    final raw = await _api.put<dynamic>(
      '/client/account/user/update',
      body: changes,
    );
    final json = asJsonMap(raw);
    if (changes.containsKey('birthday')) {
      if (!json.containsKey('birthday')) {
        throw const ApiError(
          '当前服务未返回生日保存结果，请稍后重试',
          kind: ApiErrorKind.configuration,
          code: 'BIRTHDAY_RECEIPT_MISSING',
        );
      }
      final expected = changes['birthday'];
      final returned = json['birthday']?.toString().trim();
      if (returned != expected) {
        throw const ApiError(
          '生日保存结果与提交内容不一致，请核对资料',
          kind: ApiErrorKind.protocol,
          code: 'BIRTHDAY_RECEIPT_MISMATCH',
        );
      }
    }
    return _profile(json);
  }

  Future<List<FavoriteGameOption>> listFavoriteGameOptions() async {
    final raw = await _api.get<dynamic>(
      '/client/account/user/favorite-game-options',
    );
    if (raw is! List) return const [];
    final options = <FavoriteGameOption>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final json = asJsonMap(item);
      final code = asString(json['code']);
      final name = asString(json['name'], code);
      if (code.isNotEmpty && name.isNotEmpty) {
        options.add(FavoriteGameOption(code: code, name: name));
      }
    }
    return options;
  }

  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
    String mimeType = 'image/png',
  }) async {
    final resolvedFileName = fileName.trim().isEmpty
        ? 'avatar.png'
        : fileName.trim();
    final dto = asJsonMap(
      await _api.upload<dynamic>(
        '/client/infra/file/upload',
        MultipartFileUpload(
          fieldName: 'file',
          fileName: resolvedFileName,
          mimeType: mimeType.trim().isEmpty ? 'image/png' : mimeType.trim(),
          bytes: bytes,
          fields: {'fileName': resolvedFileName, 'subBucket': 'account-avatar'},
        ),
      ),
    );
    final previewUrl = asString(dto['previewUrl']);
    if (previewUrl.isEmpty) {
      throw const ApiError('暂未取得头像上传结果，请重新上传', kind: ApiErrorKind.protocol);
    }
    return previewUrl;
  }

  AccountProfile _profile(dynamic value) {
    final json = asJsonMap(value);
    if (asId(json['id']).isEmpty) {
      throw const ApiError('未取得本人资料，请重新读取', kind: ApiErrorKind.protocol);
    }
    final favoriteGameCodes = <String>[];
    final favoriteGames = <String>[];
    if (json['favoriteGames'] case final List games) {
      for (final game in games) {
        if (game is! Map) continue;
        final map = asJsonMap(game);
        final code = asString(map['code']);
        final name = asString(map['name'], code);
        if (code.isNotEmpty) favoriteGameCodes.add(code);
        if (name.isNotEmpty) favoriteGames.add(name);
      }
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
      birthdayKnown: json.containsKey('birthday'),
      favoriteGames: favoriteGames,
      favoriteGameCodes: favoriteGameCodes,
      bio: asString(json['bio']),
      city: asString(json['city']),
    );
  }

  Future<RealnameSummary> realname() async {
    final json = asJsonMap(
      await _api.get<dynamic>('/client/account/realname/me'),
    );
    return _realnameSummary(json);
  }

  Future<RealnameSummary> submitRealname({
    required String name,
    required String idCard,
    required bool retry,
  }) async {
    final body = {
      'realName': name.trim(),
      'idCardNo': idCard.trim().toUpperCase(),
    };
    final data = retry
        ? await _api.put<dynamic>(
            '/client/account/realname/resubmit',
            body: body,
          )
        : await _api.post<dynamic>(
            '/client/account/realname/submit',
            body: body,
          );
    return _realnameSummary(asJsonMap(data));
  }

  RealnameSummary _realnameSummary(Map<String, dynamic> json) {
    final code = int.tryParse(json['verifyStatus'].toString());
    if (code == null || code < 0 || code > 3) {
      throw const ApiError('未获取到实名状态，请重试', kind: ApiErrorKind.protocol);
    }
    return RealnameSummary(
      status: switch (code) {
        2 => RealnameStatus.verified,
        0 when asInt(json['isRealname']) == 1 => RealnameStatus.verified,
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
