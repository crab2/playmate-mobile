/// 与 PC 客户端 LoginPage / AccountRegisterModal 保持同一套账号字段与校验。
abstract final class AuthFields {
  static final loginMobile = RegExp(r'^1\d{10}$');
  static final registerMobile = RegExp(r'^1[3-9]\d{9}$');
  static final smsCode = RegExp(r'^\d{6}$');

  static bool isLoginMobile(String value) => loginMobile.hasMatch(value.trim());

  static bool isRegisterMobile(String value) =>
      registerMobile.hasMatch(value.trim());

  static bool isLoginPassword(String value) =>
      value.length >= 4 && value.length <= 32;

  static bool isRegisterPassword(String value) =>
      value.length >= 8 &&
      value.length <= 20 &&
      RegExp(r'[A-Za-z]').hasMatch(value) &&
      RegExp(r'\d').hasMatch(value);

  static bool isSmsCode(String value) => smsCode.hasMatch(value.trim());
}
