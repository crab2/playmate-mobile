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
    this.favoriteGames = const [],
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
  final List<String> favoriteGames;

  String get gender => switch (sex) {
    1 => '男',
    2 => '女',
    _ => '保密',
  };

  AccountProfile editBasics({
    required String nickname,
    required int sex,
    required String city,
    required String bio,
  }) => AccountProfile(
    id: id,
    mobile: mobile,
    avatarUrl: avatarUrl,
    realname: realname,
    playmate: playmate,
    birthday: birthday,
    favoriteGames: favoriteGames,
    nickname: nickname.trim(),
    sex: sex,
    city: city.trim(),
    bio: bio.trim(),
  );

  Map<String, dynamic> changesFrom(AccountProfile before) => {
    if (nickname != before.nickname) 'nickname': nickname,
    if (sex != before.sex) 'sex': sex,
    if (city != before.city) 'city': city,
    if (bio != before.bio) 'bio': bio,
  };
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
