import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/api_client.dart';
import 'core/http_transport.dart';
import 'core/session/authorized_client.dart';
import 'core/session/session_manager.dart';
import 'core/session/session_store.dart';
import 'core/settings_store.dart';
import 'features/auth/auth_api.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/biometric_service.dart';
import 'features/profile/profile_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final settings = SettingsStore(await SharedPreferences.getInstance());
  await settings.load();

  final transport = HttpTransport();
  final store = SessionStore();
  final session = SessionManager(transport, store);
  final client = AuthorizedClient(transport, session);
  final profileApi = ProfileApi(client);

  final auth = AuthController(
    authApi: AuthApi(transport),
    profileApi: profileApi,
    session: session,
    store: store,
    biometrics: DeviceBiometricService(),
  )..start();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: auth),
        Provider.value(value: profileApi),
        Provider(create: (_) => ApiClient(client)),
      ],
      child: const ExpenseTrackerApp(),
    ),
  );
}
