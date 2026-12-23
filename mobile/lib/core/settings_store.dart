import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Settings of this install: first-sync range and device id.
/// The server address is fixed in ApiConstants.
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._prefs, [FlutterSecureStorage? secure]) : _secure = secure ?? const FlutterSecureStorage();

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  static const _kDeviceId = 'device_id';
  static const _kLookbackDays = 'lookback_days';

  Future<void> load() async {
    // Left over from earlier versions: an API key, then a typed-in server address.
    await _secure.delete(key: 'api_key');
    await _secure.delete(key: 'base_url');
  }

  /// How far back the very first sync reads.
  int get lookbackDays => _prefs.getInt(_kLookbackDays) ?? 90;

  Future<void> setLookbackDays(int days) async {
    await _prefs.setInt(_kLookbackDays, days);
    notifyListeners();
  }

  /// A random id for this install, sent with each batch so the server knows the source.
  String get deviceId {
    var id = _prefs.getString(_kDeviceId);
    if (id == null) {
      final r = Random.secure();
      id = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      _prefs.setString(_kDeviceId, id);
    }
    return id;
  }

  SyncProgress syncProgressFor(String userId) => SyncProgress(_prefs, userId);
}

/// How far this phone's SMS have been uploaded for one user. Kept per user, so
/// someone else signing in on the same phone starts with a full first sync.
class SyncProgress {
  SyncProgress(this._prefs, String userId)
      : _kLastSms = 'last_sync_millis_$userId',
        _kLastRun = 'last_sync_run_millis_$userId';

  final SharedPreferences _prefs;
  final String _kLastSms;
  final String _kLastRun;

  /// Date of the newest SMS already uploaded. Null before the first sync.
  DateTime? get lastSms => _date(_kLastSms);
  Future<void> setLastSms(DateTime value) => _prefs.setInt(_kLastSms, value.millisecondsSinceEpoch);

  /// When the user last ran a sync (for display).
  DateTime? get lastRun => _date(_kLastRun);
  Future<void> setLastRun(DateTime value) => _prefs.setInt(_kLastRun, value.millisecondsSinceEpoch);

  /// Forget progress so the next sync re-reads the look-back window. The server ignores repeats.
  Future<void> reset() => _prefs.remove(_kLastSms);

  DateTime? _date(String key) {
    final v = _prefs.getInt(key);
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }
}
