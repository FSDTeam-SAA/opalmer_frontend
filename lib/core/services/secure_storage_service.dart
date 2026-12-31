import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  static const _storage = FlutterSecureStorage();

  static const _tokenKey = 'jwt_token';
  static const _userKey = 'user_data';
  static const _rememberedPrefix = 'remembered_id_';
  static const _endWithAppKey = 'session_ends_with_app';

  Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  Future<void> saveUserData(String userData) async {
    await _storage.write(key: _userKey, value: userData);
  }

  Future<String?> getUserData() async {
    return await _storage.read(key: _userKey);
  }

  /// The ID last used with "Remember me" on this role's sign-in page.
  /// Passwords are never stored.
  Future<String?> rememberedId(String role) =>
      _storage.read(key: '$_rememberedPrefix$role');

  /// Saves the sign-in choice. Without "Remember me" the ID is forgotten and
  /// the session ends when the app is closed.
  Future<void> saveRememberMe(String role, String id, bool remember) async {
    if (remember) {
      await _storage.write(key: '$_rememberedPrefix$role', value: id);
      await _storage.delete(key: _endWithAppKey);
    } else {
      await _storage.delete(key: '$_rememberedPrefix$role');
      await _storage.write(key: _endWithAppKey, value: 'true');
    }
  }

  /// Called once when the app starts: the saved session, or null when there
  /// is none, it was not to be remembered, or it has expired.
  Future<String?> restoreSession() async {
    final token = await getToken();
    if (token == null || token.isEmpty) return null;
    if (await _storage.read(key: _endWithAppKey) == 'true' ||
        tokenExpired(token)) {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
      return null;
    }
    return token;
  }

  static bool tokenExpired(String token, {DateTime? now}) {
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))),
      );
      final exp = payload is Map ? payload['exp'] : null;
      return exp is int &&
          !DateTime.fromMillisecondsSinceEpoch(
            exp * 1000,
          ).isAfter(now ?? DateTime.now());
    } catch (_) {
      // Unreadable here: let the server decide.
      return false;
    }
  }

  /// Signs this device out. Remembered IDs stay for the next sign-in.
  Future<void> clearAll() async {
    final remembered = (await _storage.readAll()).entries
        .where((entry) => entry.key.startsWith(_rememberedPrefix))
        .toList();
    await _storage.deleteAll();
    for (final entry in remembered) {
      await _storage.write(key: entry.key, value: entry.value);
    }
  }
}
