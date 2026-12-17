class LoginCommand {
  const LoginCommand({required this.mobile, required this.password});

  final String mobile;
  final String password;
}

class SendRegisterCodeCommand {
  const SendRegisterCodeCommand({required this.mobile});

  final String mobile;
}

class RegisterCodeDelivery {
  const RegisterCodeDelivery({
    required this.sendToken,
    required this.expiresInSeconds,
    required this.retryAfterSeconds,
  });

  final String sendToken;
  final int expiresInSeconds;
  final int retryAfterSeconds;
}

typedef RegistrationDocument = ({String version, String text});
typedef RegistrationAgreements = ({
  RegistrationDocument user,
  RegistrationDocument privacy,
});

class RegisterCommand {
  const RegisterCommand({
    required this.mobile,
    required this.password,
    required this.confirmPassword,
    required this.sendToken,
    required this.verificationCode,
    required this.requestNo,
    required this.agreementAccepted,
    required this.agreements,
  });

  final String mobile;
  final String password;
  final String confirmPassword;
  final String sendToken;
  final String verificationCode;
  final String requestNo;
  final bool agreementAccepted;
  final RegistrationAgreements agreements;
}

class ResetPasswordCommand {
  const ResetPasswordCommand({
    required this.mobile,
    required this.password,
    required this.confirmPassword,
    required this.verificationCode,
    required this.requestNo,
    this.sendToken,
  });

  final String mobile;
  final String password;
  final String confirmPassword;
  final String verificationCode;
  final String requestNo;
  final String? sendToken;
}

class AuthenticatedAccount {
  const AuthenticatedAccount({
    required this.userId,
    required this.identityCodes,
  });

  final String userId;
  final List<String> identityCodes;
}

class CurrentAccount {
  const CurrentAccount({
    required this.id,
    required this.mobile,
    required this.identityCodes,
    required this.nickname,
    required this.avatarUrl,
    required this.enabled,
    required this.realname,
    required this.playmate,
    this.sex,
    this.playmateProfileId,
  });

  final String id;
  final String mobile;
  final List<String> identityCodes;
  final String nickname;
  final String avatarUrl;
  final bool enabled;
  final bool realname;
  final bool playmate;
  final int? sex;
  final String? playmateProfileId;

  String get displayName {
    if (nickname.trim().isNotEmpty) return nickname.trim();
    if (mobile.length >= 4) return '玩家${mobile.substring(mobile.length - 4)}';
    return '玩家';
  }

  String get maskedMobile => maskAccountMobile(mobile);
}

String maskAccountMobile(String mobile) {
  if (mobile.isEmpty || mobile.contains('*')) return mobile;
  if (mobile.length < 8) return '已绑定';
  return '${mobile.substring(0, 3)}****${mobile.substring(mobile.length - 4)}';
}

class ClubBrand {
  const ClubBrand({
    required this.tenantCode,
    required this.tenantName,
    required this.tenantShortName,
    required this.brandSlogan,
    required this.brandThemeColor,
    required this.brandLogoUrl,
    required this.status,
    required this.playerCount,
    required this.playmateCount,
  });

  final String tenantCode;
  final String tenantName;
  final String tenantShortName;
  final String brandSlogan;
  final String brandThemeColor;
  final String brandLogoUrl;
  final int? status;
  final int playerCount;
  final int playmateCount;

  bool get disabled => status == 1;

  String get displayName =>
      tenantName.isNotEmpty ? tenantName : tenantShortName;
}
