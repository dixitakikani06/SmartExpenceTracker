import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Asks the phone to check the owner's fingerprint or face. Nothing biometric is
/// ever visible to this app or sent to the server.
abstract interface class BiometricService {
  /// True when the phone has a fingerprint or face set up.
  Future<bool> isAvailable();

  /// Returns null on success, otherwise a message for the user.
  Future<String?> authenticate(String reason);
}

class DeviceBiometricService implements BiometricService {
  DeviceBiometricService([LocalAuthentication? auth]) : _auth = auth ?? LocalAuthentication();
  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<String?> authenticate(String reason) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      return ok ? null : 'Not recognized. Try again.';
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.userRequestedFallback ||
        LocalAuthExceptionCode.timeout =>
          'Cancelled.',
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noCredentialsSet =>
          'No fingerprint or face is set up. Add one in your phone settings.',
        LocalAuthExceptionCode.temporaryLockout => 'Too many attempts. Wait 30 seconds and try again.',
        LocalAuthExceptionCode.biometricLockout => 'Too many attempts. Unlock your phone with its PIN first.',
        _ => 'Fingerprint or face unlock is not available right now.',
      };
    } on PlatformException {
      return 'Fingerprint or face unlock is not available right now.';
    }
  }
}
