enum RealnameStatus { unverified, verified, failed }

class RealnameSummary {
  const RealnameSummary({
    required this.status,
    this.realNameMasked = '',
    this.idCardNoMasked = '',
    this.verifyRemark = '',
  });

  final RealnameStatus status;
  final String realNameMasked;
  final String idCardNoMasked;
  final String verifyRemark;

  bool get verified => status == RealnameStatus.verified;
}

class FavoriteGameOption {
  const FavoriteGameOption({required this.code, required this.name});

  final String code;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is FavoriteGameOption && other.code == code && other.name == name;

  @override
  int get hashCode => Object.hash(code, name);
}

class AccountProfile {
  const AccountProfile({
    required this.id,
    required this.mobile,
    required this.nickname,
    required this.avatarUrl,
    required this.realname,
    required this.playmate,
    this.sex = 0,
    this.birthday = '',
    this.birthdayKnown = true,
    this.favoriteGames = const [],
    this.favoriteGameCodes = const [],
    this.bio = '',
    this.city = '',
  });

  final String id;
  final String mobile;
  final String nickname;
  final String avatarUrl;
  final bool realname;
  final bool playmate;
  final String bio;
  final String city;
  final int sex;
  final String birthday;

  /// 服务端响应中是否明确包含 `birthday` 字段（用于兼容旧版 Core 与生日回执核对）。
  final bool birthdayKnown;
  final List<String> favoriteGames;
  final List<String> favoriteGameCodes;

  String get gender => switch (sex) {
    1 => '男',
    2 => '女',
    _ => '保密',
  };

  AccountProfile copyWith({
    String? id,
    String? mobile,
    String? nickname,
    String? avatarUrl,
    bool? realname,
    bool? playmate,
    int? sex,
    String? birthday,
    bool? birthdayKnown,
    List<String>? favoriteGames,
    List<String>? favoriteGameCodes,
    String? bio,
    String? city,
  }) => AccountProfile(
    id: id ?? this.id,
    mobile: mobile ?? this.mobile,
    nickname: nickname ?? this.nickname,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    realname: realname ?? this.realname,
    playmate: playmate ?? this.playmate,
    sex: sex ?? this.sex,
    birthday: birthday ?? this.birthday,
    birthdayKnown: birthdayKnown ?? this.birthdayKnown,
    favoriteGames: favoriteGames ?? this.favoriteGames,
    favoriteGameCodes: favoriteGameCodes ?? this.favoriteGameCodes,
    bio: bio ?? this.bio,
    city: city ?? this.city,
  );

  AccountProfile editBasics({
    required String nickname,
    required int sex,
    required String city,
    required String bio,
    String? avatarUrl,
    String? birthday,
    List<String>? favoriteGames,
    List<String>? favoriteGameCodes,
  }) => AccountProfile(
    id: id,
    mobile: mobile,
    avatarUrl: (avatarUrl ?? this.avatarUrl).trim(),
    realname: realname,
    playmate: playmate,
    birthday: (birthday ?? this.birthday).trim(),
    birthdayKnown: birthday != null ? true : birthdayKnown,
    favoriteGames: favoriteGames ?? this.favoriteGames,
    favoriteGameCodes: favoriteGameCodes ?? this.favoriteGameCodes,
    nickname: nickname.trim(),
    sex: sex,
    city: city.trim(),
    bio: bio.trim(),
  );

  Map<String, dynamic> changesFrom(
    AccountProfile before, {
    bool sexLocked = false,
    bool birthdayLocked = false,
  }) {
    final patch = <String, dynamic>{};
    if (nickname.trim() != before.nickname.trim()) {
      patch['nickname'] = nickname.trim();
    }
    if (avatarUrl.trim() != before.avatarUrl.trim()) {
      patch['avatar'] = avatarUrl.trim();
    }
    if (!sexLocked && sex != before.sex) {
      patch['sex'] = sex;
    }
    if (city.trim() != before.city.trim()) {
      patch['city'] = city.trim();
    }
    if (bio.trim() != before.bio.trim()) {
      patch['bio'] = bio.trim();
    }
    final nextBirthday = birthday.trim().isEmpty ? null : birthday.trim();
    final baseBirthday = before.birthday.trim().isEmpty
        ? null
        : before.birthday.trim();
    if (!birthdayLocked && nextBirthday != baseBirthday) {
      patch['birthday'] = nextBirthday;
    }
    final currentGames = Set<String>.of(before.favoriteGameCodes);
    final nextGames = Set<String>.of(favoriteGameCodes);
    if (currentGames.length != nextGames.length ||
        nextGames.any((code) => !currentGames.contains(code))) {
      patch['favoriteGameCodes'] = nextGames.toList();
    }
    return patch;
  }
}

class PlaymateApplicationSummary {
  const PlaymateApplicationSummary({
    required this.status,
    this.applicationNo = '',
    this.auditRemark = '',
    this.playmateProfileId,
  });

  /// 0 未申请，1 审核中，2 已认证，3 未通过
  final int status;
  final String applicationNo;
  final String auditRemark;
  final String? playmateProfileId;
}
