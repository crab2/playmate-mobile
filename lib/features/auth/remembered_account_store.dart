import 'package:shared_preferences/shared_preferences.dart';

class RememberedAccountStore {
  RememberedAccountStore(this._tenantCode);

  final String _tenantCode;

  String get _key => 'origin.auth.remembered.mobile.$_tenantCode';

  Future<String> read() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key)?.trim() ?? '';
  }

  Future<void> write(String mobile) async {
    final prefs = await SharedPreferences.getInstance();
    final value = mobile.trim();
    if (value.isEmpty) {
      await prefs.remove(_key);
      return;
    }
    await prefs.setString(_key, value);
  }

  Future<void> clear() => write('');
}
