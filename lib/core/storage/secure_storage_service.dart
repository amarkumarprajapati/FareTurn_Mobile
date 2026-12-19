import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Securely stores authentication tokens and session metadata.
/// Never stores plain-text passwords.
class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const String _accessTokenKey = 'bus_connect_access_token';
  static const String _refreshTokenKey = 'bus_connect_refresh_token';
  static const String _userRoleKey = 'bus_connect_user_role';
  static const String _selectedRoleKey = 'bus_connect_selected_role';
  static const String _userIdKey = 'bus_connect_user_id';

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<void> saveSessionMeta({
    required String userId,
    required String role,
  }) async {
    await _storage.write(key: _userIdKey, value: userId);
    await _storage.write(key: _userRoleKey, value: role);
  }

  Future<void> saveSelectedRole(String role) =>
      _storage.write(key: _selectedRoleKey, value: role);

  Future<String?> getSelectedRole() => _storage.read(key: _selectedRoleKey);

  Future<String?> getAccessToken() => _storage.read(key: _accessTokenKey);

  Future<String?> getRefreshToken() => _storage.read(key: _refreshTokenKey);

  Future<String?> getUserRole() => _storage.read(key: _userRoleKey);

  Future<String?> getUserId() => _storage.read(key: _userIdKey);

  Future<void> clearAll() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _userRoleKey);
    await _storage.delete(key: _selectedRoleKey);
    await _storage.delete(key: _userIdKey);
  }
}
