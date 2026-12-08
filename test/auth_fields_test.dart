import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/features/auth/auth_fields.dart';

void main() {
  test('登录手机号与 PC 客户端一致：1 开头 11 位', () {
    expect(AuthFields.isLoginMobile('17000000001'), isTrue);
    expect(AuthFields.isLoginMobile('18000000002'), isTrue);
    expect(AuthFields.isLoginMobile('1700000000'), isFalse);
  });

  test('登录密码长度为 4–32 位', () {
    expect(AuthFields.isLoginPassword('Example123'), isTrue);
    expect(AuthFields.isLoginPassword('123'), isFalse);
  });

  test('注册密码需 8–20 位且同时包含字母和数字', () {
    expect(AuthFields.isRegisterPassword('Example123'), isTrue);
    expect(AuthFields.isRegisterPassword('password'), isFalse);
    expect(AuthFields.isRegisterPassword('12345678'), isFalse);
  });
}
