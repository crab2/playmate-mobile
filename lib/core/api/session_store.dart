import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class SessionTokens {
  const SessionTokens({
    required this.accessToken,
    required this.refreshToken,
    this.expiresTime,
  });

  final String accessToken;
  final String refreshToken;
  final String? expiresTime;

  bool get isPresent => accessToken.isNotEmpty && refreshToken.isNotEmpty;
}

class SessionStore {
  SessionStore({
    FlutterSecureStorage? storage,
    Duration ioTimeout = const Duration(seconds: 3),
  }) : _storage =
           storage ?? const FlutterSecureStorage(aOptions: _androidOptions),
       _ioTimeout = ioTimeout;

  static const _accessKey = 'origin.session.accessToken';
  static const _refreshKey = 'origin.session.refreshToken';
  static const _expiresKey = 'origin.session.expiresTime';
  static const _deviceKey = 'origin.device.id';
  static const _androidOptions = AndroidOptions(
    encryptedSharedPreferences: true,
    resetOnError: true,
  );

  final FlutterSecureStorage _storage;
  final Duration _ioTimeout;
  SessionTokens? _tokens;
  String? _deviceId;
  int _generation = 0;

  SessionTokens? get tokens => _tokens;
  int get generation => _generation;

  bool get hasSession => _tokens?.isPresent == true;

  String? get accessToken => _tokens?.accessToken;

  String? get refreshToken => _tokens?.refreshToken;

  String get deviceId => _deviceId ?? '';

  Future<void> load() async {
    _deviceId = await _loadDeviceId();
    try {
      final access = await _read(_accessKey);
      final refresh = await _read(_refreshKey);
      final expires = await _read(_expiresKey);
      if (access != null &&
          access.isNotEmpty &&
          refresh != null &&
          refresh.isNotEmpty) {
        _tokens = SessionTokens(
          accessToken: access,
          refreshToken: refresh,
          expiresTime: expires,
        );
      }
    } catch (error) {
      debugPrint('SessionStore.load tokens: $error');
      _tokens = null;
    }
  }

  Future<void> save(SessionTokens tokens, {bool rotating = false}) async {
    if (!rotating) _generation++;
    _tokens = tokens;
    try {
      await _write(_accessKey, tokens.accessToken);
      await _write(_refreshKey, tokens.refreshToken);
      if (tokens.expiresTime == null) {
        await _delete(_expiresKey);
      } else {
        await _write(_expiresKey, tokens.expiresTime!);
      }
    } catch (error) {
      debugPrint('SessionStore.save: $error');
    }
  }

  Future<void> clear() async {
    _generation++;
    _tokens = null;
    try {
      await _delete(_accessKey);
      await _delete(_refreshKey);
      await _delete(_expiresKey);
    } catch (error) {
      debugPrint('SessionStore.clear: $error');
    }
  }

  Future<String> _loadDeviceId() async {
    try {
      return await _ensureDeviceId().timeout(_ioTimeout);
    } catch (error) {
      debugPrint('SessionStore.deviceId: $error');
      return const Uuid().v4();
    }
  }

  Future<String> _ensureDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = const Uuid().v4();
    await prefs.setString(_deviceKey, created);
    return created;
  }

  Future<String?> _read(String key) {
    return _storage
        .read(key: key, aOptions: _androidOptions)
        .timeout(_ioTimeout);
  }

  Future<void> _write(String key, String value) {
    return _storage
        .write(key: key, value: value, aOptions: _androidOptions)
        .timeout(_ioTimeout);
  }

  Future<void> _delete(String key) {
    return _storage
        .delete(key: key, aOptions: _androidOptions)
        .timeout(_ioTimeout);
  }
}
