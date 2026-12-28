import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  static const _accessToken = "access_token";
  static const _refreshToken = "refresh_token";
  static const _storage = FlutterSecureStorage();

  static Future<void> saveTokens(String access, String refresh) async {
    // Remove credentials written by older versions before saving new ones.
    await _clearLegacyTokens();
    await _storage.write(key: _accessToken, value: access);
    await _storage.write(key: _refreshToken, value: refresh);
  }

  static Future<String?> getAccessToken() async {
    await _clearLegacyTokens();
    return _storage.read(key: _accessToken);
  }

  static Future<String?> getRefreshToken() async {
    await _clearLegacyTokens();
    return _storage.read(key: _refreshToken);
  }

  static Future<void> clearTokens() async {
    await _storage.delete(key: _accessToken);
    await _storage.delete(key: _refreshToken);
    await _clearLegacyTokens();
  }

  static Future<void> _clearLegacyTokens() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accessToken);
    await prefs.remove(_refreshToken);
  }
}
