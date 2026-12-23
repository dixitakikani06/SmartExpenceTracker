import 'package:expense_tracker/core/http_transport.dart';
import 'package:expense_tracker/features/auth/auth_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_server.dart';

const _phone = '+919876543210';
const _anyCall = ApiRequest('GET', '/api/v1/users/profile');

void main() {
  late FakeServer server;
  late FakeBiometrics biometrics;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestApp.clearStorage();
    server = FakeServer();
    biometrics = FakeBiometrics();
  });

  Future<TestApp> launch() => TestApp.launch(server, biometrics);

  Future<TestApp> signedIn({bool biometric = false}) async {
    final app = await launch();
    await app.auth.verifyOtp(_phone, '123456');
    if (biometric) expect(await app.auth.setBiometric(true), isNull);
    return app;
  }

  test('signs in, stays signed in after a restart, and signs out', () async {
    expect((await launch()).auth.status, AuthStatus.signedOut);
    await signedIn();

    final app = await launch();
    expect(app.auth.status, AuthStatus.signedIn);

    await app.auth.signOut();
    expect(server.loggedOut, ['refresh-2']);
    expect((await launch()).auth.status, AuthStatus.signedOut);
  });

  test('a new account is asked for a name once', () async {
    final app = await signedIn();
    expect(app.auth.needsName, isTrue);

    await app.auth.updateProfile(fullName: 'Asha');
    expect(app.auth.needsName, isFalse);
    expect(app.auth.user?.displayName, 'Asha');

    expect((await launch()).auth.needsName, isFalse); // remembered after a restart
  });

  test('calls that fail together share one refresh', () async {
    final app = await signedIn();
    server.accessExpired = true;
    await Future.wait([for (var i = 0; i < 5; i++) app.client.send(_anyCall)]);
    expect(server.refreshCalls, 1);
    expect(app.auth.status, AuthStatus.signedIn);
  });

  test('a revoked session signs out; a network problem does not', () async {
    final app = await signedIn();
    server
      ..accessExpired = true
      ..offline = true;
    await expectLater(app.client.send(_anyCall), throwsA(isA<ApiException>()));
    expect(app.auth.status, AuthStatus.signedIn);

    server
      ..offline = false
      ..sessionRevoked = true;
    await expectLater(app.client.send(_anyCall), throwsA(isA<ApiException>()));
    await pumpEventQueue();
    expect(app.auth.status, AuthStatus.signedOut);
    expect(app.auth.notice, contains('session has ended'));
  });

  test('opens offline with the last known profile, and signs out offline', () async {
    await signedIn();
    server.offline = true;
    final app = await launch();
    expect(app.auth.status, AuthStatus.signedIn);
    expect(app.auth.user!.phoneNumber, _phone);

    await app.auth.signOut();
    expect((await launch()).auth.status, AuthStatus.signedOut);
  });

  test('biometric unlock guards the next start', () async {
    await signedIn(biometric: true);
    final app = await launch();
    expect(app.auth.status, AuthStatus.locked);
    expect(app.auth.user, isNull);

    biometrics.problem = 'Cancelled.';
    expect(await app.auth.unlock(), 'Cancelled.');
    expect(app.auth.status, AuthStatus.locked);

    biometrics.problem = null;
    expect(await app.auth.unlock(), isNull);
    expect(app.auth.status, AuthStatus.signedIn);
  });

  test('biometric cannot be turned on without passing the check', () async {
    final app = await signedIn();
    biometrics.problem = 'Cancelled.';
    expect(await app.auth.setBiometric(true), 'Cancelled.');
    expect(app.auth.biometricOn, isFalse);
    expect(server.biometricEnabled, isFalse);
  });

  test('removed fingerprints, or a server-side switch-off, require a new code', () async {
    await signedIn(biometric: true);
    biometrics.available = false;
    expect((await launch()).auth.status, AuthStatus.signedOut);

    biometrics.available = true;
    await signedIn(biometric: true);
    server.biometricEnabled = false;
    final app = await launch();
    await app.auth.unlock();
    expect(app.auth.status, AuthStatus.signedOut);
    expect(app.auth.notice, contains('turned off'));
  });

  test('biometric survives an expired session, but not a different user', () async {
    final app = await signedIn(biometric: true);
    server
      ..accessExpired = true
      ..sessionRevoked = true;
    await expectLater(app.client.send(_anyCall), throwsA(isA<ApiException>()));
    await pumpEventQueue();

    await app.auth.verifyOtp(_phone, '123456');
    expect(app.auth.biometricOn, isTrue);

    await app.session.end();
    server.userId = 'user-2';
    await app.auth.verifyOtp(_phone, '123456');
    expect(app.auth.biometricOn, isFalse);
  });

  test('sync progress is separate for each user', () async {
    final settings = (await launch()).settings;
    await settings.syncProgressFor('a').setLastSms(DateTime(2026, 12, 1));
    expect(settings.syncProgressFor('a').lastSms, DateTime(2026, 12, 1));
    expect(settings.syncProgressFor('b').lastSms, isNull);
  });
}
