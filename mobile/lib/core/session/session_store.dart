import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session_models.dart';

/// Tokens, the last known profile and the biometric switch, in encrypted storage.
class SessionStore {
  SessionStore([FlutterSecureStorage? secure]) : _secure = secure ?? const FlutterSecureStorage();

  final FlutterSecureStorage _secure;

  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';
  static const _kUser = 'cached_user';
  static const _kBiometric = 'biometric_enabled';

  Future<AuthTokens?> readTokens() async {
    final access = await _read(_kAccess);
    final refresh = await _read(_kRefresh);
    return access == null || refresh == null ? null : AuthTokens(access: access, refresh: refresh);
  }

  Future<void> saveTokens(AuthTokens tokens) async {
    await _secure.write(key: _kAccess, value: tokens.access);
    await _secure.write(key: _kRefresh, value: tokens.refresh);
  }

  /// Keeps the biometric switch: an expired session should not silently turn it off.
  Future<void> clearTokens() async {
    await _secure.delete(key: _kAccess);
    await _secure.delete(key: _kRefresh);
  }

  Future<UserProfile?> readUser() async {
    final raw = await _read(_kUser);
    if (raw == null) return null;
    try {
      return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null; // written by an older app version
    }
  }

  Future<void> saveUser(UserProfile user) => _secure.write(key: _kUser, value: jsonEncode(user.toJson()));

  Future<bool> isBiometricEnabled() async => await _read(_kBiometric) == 'true';
  Future<void> setBiometricEnabled(bool on) => _secure.write(key: _kBiometric, value: '$on');

  /// Everything about the signed-in user, for an explicit sign-out.
  Future<void> clearAll() async {
    await clearTokens();
    await _secure.delete(key: _kUser);
    await _secure.delete(key: _kBiometric);
  }

  /// Unreadable values (for example after the phone's keystore was reset) count as missing.
  Future<String?> _read(String key) async {
    try {
      return await _secure.read(key: key);
    } on PlatformException {
      return null;
    }
  }
}
