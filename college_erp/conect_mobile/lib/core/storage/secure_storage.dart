import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _kAccessToken = 'college_access_token';
  static const _kRefreshToken = 'college_refresh_token';
  static const _kUserRole = 'college_user_role';
  static const _kUserData = 'college_user_data';

  static Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _kAccessToken, value: accessToken);
    await _storage.write(key: _kRefreshToken, value: refreshToken);
  }

  static Future<String?> getAccessToken() => _storage.read(key: _kAccessToken);
  static Future<String?> getRefreshToken() => _storage.read(key: _kRefreshToken);
  static Future<void> saveRole(String role) => _storage.write(key: _kUserRole, value: role);
  static Future<String?> getRole() => _storage.read(key: _kUserRole);
  static Future<void> saveUserData(String json) => _storage.write(key: _kUserData, value: json);
  static Future<String?> getUserData() => _storage.read(key: _kUserData);

  static Future<void> clearAll() async {
    await _storage.delete(key: _kAccessToken);
    await _storage.delete(key: _kRefreshToken);
    await _storage.delete(key: _kUserRole);
    await _storage.delete(key: _kUserData);
  }
}
