import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/http_transport.dart';
import '../../core/session/session_manager.dart';
import '../../core/session/session_models.dart';
import '../../core/session/session_store.dart';
import '../profile/profile_api.dart';
import 'auth_api.dart';
import 'biometric_service.dart';

enum AuthStatus {
  /// Reading the saved session.
  starting,
  signedOut,

  /// Signed in, but waiting for a fingerprint or face.
  locked,
  signedIn,
}

/// Who is signed in, and how they got there. The app shows a screen per [status].
/// Methods that can fail throw [ApiException] or return a message for the user.
class AuthController extends ChangeNotifier {
  AuthController({
    required this._authApi,
    required this._profileApi,
    required this._session,
    required this._store,
    required this._biometrics,
  }) {
    _expiredSub = _session.expired.listen((_) => _becomeSignedOut('Your session has ended. Please sign in again.'));
  }

  final AuthApi _authApi;
  final ProfileApi _profileApi;
  final SessionManager _session;
  final SessionStore _store;
  final BiometricService _biometrics;
  late final StreamSubscription<void> _expiredSub;

  AuthStatus _status = AuthStatus.starting;
  UserProfile? _user;
  String? _notice;
  bool _biometricOn = false;

  AuthStatus get status => _status;
  UserProfile? get user => _user;

  /// Why the user was signed out, to show on the sign-in screen.
  String? get notice => _notice;

  /// A new account has no name yet; the app asks for it before anything else.
  bool get needsName => _user?.fullName?.trim().isEmpty ?? true;

  /// Whether this phone asks for a fingerprint or face when the app opens.
  bool get biometricOn => _biometricOn;

  @override
  void dispose() {
    _expiredSub.cancel();
    super.dispose();
  }

  /// Decides the first screen when the app opens.
  Future<void> start() async {
    if (!await _session.restore()) return _becomeSignedOut(null);

    _biometricOn = await _store.isBiometricEnabled();
    if (!_biometricOn) return _open();

    if (await _biometrics.isAvailable()) {
      _set(AuthStatus.locked);
    } else {
      // The fingerprints were removed from the phone, so the lock can no longer be checked.
      await _forget('Fingerprint or face unlock is no longer set up on this phone. Please sign in again.');
    }
  }

  /// Returns null on success, otherwise a message.
  Future<String?> unlock() async {
    final problem = await _biometrics.authenticate('Unlock Expense Tracker');
    if (problem == null) await _open();
    return problem;
  }

  Future<SentOtp> sendOtp(String phone) => _authApi.sendOtp(phone);

  Future<void> verifyOtp(String phone, String code) async {
    final (tokens, user) = await _authApi.verifyOtp(phone, code);
    final previous = await _store.readUser();
    // Biometric unlock belongs to the person who turned it on, not to the phone.
    _biometricOn = user.isBiometricEnabled && previous?.id == user.id && await _store.isBiometricEnabled();
    await _store.setBiometricEnabled(_biometricOn);
    await _session.start(tokens);
    await _store.saveUser(user);
    _user = user;
    _set(AuthStatus.signedIn);
  }

  Future<bool> canUseBiometrics() => _biometrics.isAvailable();

  /// Turning it on needs a successful check first, to prove the phone's owner is asking.
  /// Returns null on success, otherwise a message.
  Future<String?> setBiometric(bool on) async {
    if (on) {
      final problem = await _biometrics.authenticate('Confirm to turn on unlock');
      if (problem != null) return problem;
    }
    await _updateUser(await _profileApi.setBiometric(on));
    await _store.setBiometricEnabled(on);
    _biometricOn = on;
    notifyListeners();
    return null;
  }

  Future<void> updateProfile({required String fullName, String? email, String? country}) async =>
      _updateUser(await _profileApi.update(fullName: fullName, email: email, country: country));

  Future<void> uploadPhoto(Uint8List bytes) async => _updateUser(await _profileApi.uploadPhoto(bytes));

  /// Always signs out on this phone, even when the server cannot be told.
  Future<void> signOut() => _forget(null);

  Future<void> _open() async {
    UserProfile? user;
    try {
      user = await _profileApi.get();
      await _store.saveUser(user);
    } on ApiException catch (e) {
      if (e.isSessionOver) return _becomeSignedOut('Your session has ended. Please sign in again.');
      user = await _store.readUser(); // offline: carry on with what we know
      if (user == null) return _becomeSignedOut(e.message);
    }

    if (_biometricOn && !user.isBiometricEnabled) {
      return _forget('Fingerprint or face unlock was turned off for your account. Please sign in again.');
    }
    _user = user;
    _set(AuthStatus.signedIn);
  }

  Future<void> _updateUser(UserProfile user) async {
    if (_status != AuthStatus.signedIn) return; // signed out while waiting
    _user = user;
    notifyListeners();
    await _store.saveUser(user);
  }

  Future<void> _forget(String? notice) async {
    final refreshToken = _session.tokens?.refresh;
    await _session.end();
    await _store.clearAll();
    _biometricOn = false;
    _becomeSignedOut(notice);
    if (refreshToken != null) {
      try {
        await _authApi.logout(refreshToken);
      } on ApiException {
        // Offline: the token is gone from this phone and expires on the server by itself.
      }
    }
  }

  void _becomeSignedOut(String? notice) {
    _user = null;
    _notice = notice;
    _set(AuthStatus.signedOut);
  }

  void _set(AuthStatus status) {
    _status = status;
    notifyListeners();
  }
}
