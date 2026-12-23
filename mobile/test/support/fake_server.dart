import 'dart:convert';

import 'package:expense_tracker/core/http_transport.dart';
import 'package:expense_tracker/core/session/authorized_client.dart';
import 'package:expense_tracker/core/session/session_manager.dart';
import 'package:expense_tracker/core/session/session_store.dart';
import 'package:expense_tracker/core/settings_store.dart';
import 'package:expense_tracker/features/auth/auth_api.dart';
import 'package:expense_tracker/features/auth/auth_controller.dart';
import 'package:expense_tracker/features/auth/biometric_service.dart';
import 'package:expense_tracker/features/profile/profile_api.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Behaves like the API: one valid token pair, and refresh tokens that work once.
class FakeServer {
  int generation = 1;
  int refreshCalls = 0;
  bool offline = false;
  bool sessionRevoked = false;
  bool biometricEnabled = false;
  String userId = 'user-1';
  String? fullName;
  final loggedOut = <String>[];

  /// The access token stops working, as it does after 30 minutes.
  bool accessExpired = false;

  Map<String, dynamic> get _tokens => {'accessToken': 'access-$generation', 'refreshToken': 'refresh-$generation'};
  Map<String, dynamic> get _user =>
      {'id': userId, 'phoneNumber': '+919876543210', 'fullName': fullName, 'isBiometricEnabled': biometricEnabled};

  Future<http.Response> handle(http.Request r) async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    if (offline) throw http.ClientException('no network');
    final body = r.body.isEmpty ? const <String, dynamic>{} : jsonDecode(r.body) as Map<String, dynamic>;

    switch (r.url.path) {
      case '/api/v1/auth/send-otp':
        return _json({'expiresInSeconds': 300, 'resendAfterSeconds': 60, 'developmentCode': null});
      case '/api/v1/auth/verify-otp':
        if (body['code'] != '123456') return _problem(400, 'Wrong code. 4 attempts left.');
        generation++;
        accessExpired = false;
        return _json({'tokens': _tokens, 'user': _user, 'isNewUser': true});
      case '/api/v1/auth/refresh-token':
        refreshCalls++;
        if (sessionRevoked || body['refreshToken'] != 'refresh-$generation') return _problem(401, 'Session over.');
        generation++;
        accessExpired = false;
        return _json(_tokens);
      case '/api/v1/auth/logout':
        loggedOut.add(body['refreshToken'] as String);
        return http.Response('', 204);
    }

    if (accessExpired || r.headers['Authorization'] != 'Bearer access-$generation') return http.Response('', 401);
    if (r.url.path.endsWith('/biometric')) biometricEnabled = body['isEnabled'] as bool;
    if (r.method == 'PUT' && r.url.path == '/api/v1/users/profile') fullName = body['fullName'] as String;
    return _json(_user);
  }

  static http.Response _json(Object body) => http.Response(jsonEncode(body), 200);
  static http.Response _problem(int status, String detail) => http.Response(jsonEncode({'detail': detail}), status);
}

class FakeBiometrics implements BiometricService {
  bool available = true;
  String? problem;

  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<String?> authenticate(String reason) async => problem;
}

/// One run of the app. Create another on the same storage to simulate a restart.
class TestApp {
  TestApp._(this.settings, this.store, this.session, this.client, this.auth);

  final SettingsStore settings;
  final SessionStore store;
  final SessionManager session;
  final AuthorizedClient client;
  final AuthController auth;

  static void clearStorage() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  }

  static Future<TestApp> launch(FakeServer server, FakeBiometrics biometrics) async {
    final settings = SettingsStore(await SharedPreferences.getInstance());
    await settings.load();
    final transport = HttpTransport(MockClient(server.handle), 'http://test');
    final store = SessionStore();
    final session = SessionManager(transport, store);
    final client = AuthorizedClient(transport, session);
    final auth = AuthController(
      authApi: AuthApi(transport),
      profileApi: ProfileApi(client),
      session: session,
      store: store,
      biometrics: biometrics,
    );
    await auth.start();
    return TestApp._(settings, store, session, client, auth);
  }
}
