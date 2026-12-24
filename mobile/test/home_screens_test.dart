import 'package:expense_tracker/app.dart';
import 'package:expense_tracker/core/api_client.dart';
import 'package:expense_tracker/core/settings_store.dart';
import 'package:expense_tracker/features/auth/auth_controller.dart';
import 'package:expense_tracker/features/dashboard/dashboard_controller.dart';
import 'package:expense_tracker/features/profile/profile_api.dart';
import 'package:expense_tracker/features/sms/sms_uploader.dart';
import 'package:expense_tracker/features/sms/sync_service.dart';
import 'package:expense_tracker/ui/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_server.dart';

/// Opens the signed-in screens against the fake API, on a phone and on a tablet,
/// and names an unnamed payment through the editor.
void main() {
  for (final (label, size) in const [('phone', Size(360, 780)), ('tablet', Size(1200, 800))]) {
    testWidgets('home, editor, transactions and profile on a $label', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      // No SMS plugin in tests: no permission, no incoming messages.
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(const MethodChannel('com.mit.expense_tracker/sms'), (call) async => false);
      messenger.setMockStreamHandler(
        const EventChannel('com.mit.expense_tracker/sms_events'),
        MockStreamHandler.inline(onListen: (_, _) {}),
      );

      TestApp.clearStorage();
      final server = FakeServer()..fullName = 'Asha Patel';
      final app = (await tester.runAsync(() async {
        final app = await TestApp.launch(server, FakeBiometrics());
        await app.auth.verifyOtp('+919876543210', '123456');
        return app;
      }))!;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsStore>.value(value: app.settings),
            ChangeNotifierProvider<AuthController>.value(value: app.auth),
            Provider.value(value: ProfileApi(app.client)),
            Provider(create: (_) => ApiClient(app.client)),
            Provider(create: (c) => c.read<SettingsStore>().syncProgressFor('user-1')),
            Provider(
              create: (c) => SyncService(
                c.read<SettingsStore>(),
                c.read<SyncProgress>(),
                SmsUploader(c.read<ApiClient>(), 'device'),
              ),
            ),
            ChangeNotifierProvider(
              create: (c) => DashboardController(c.read<ApiClient>(), c.read<SyncService>(), c.read<SyncProgress>()),
            ),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: const HomeShell()),
        ),
      );

      Future<void> settle() async {
        for (var i = 0; i < 15; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      await settle();
      expect(find.textContaining('Spent in'), findsOneWidget);
      expect(find.text('Asha Patel'), findsWidgets);
      expect(find.text('Add a name'), findsOneWidget);
      expect(find.text('Read my bank SMS'), findsOneWidget);

      // Name the payment the SMS did not name.
      await tester.ensureVisible(find.text('ramesh@okaxis'));
      await settle();
      await tester.tap(find.text('ramesh@okaxis'));
      await settle();
      await tester.enterText(find.byKey(const Key('txn-name')), 'Ramesh');
      await settle(); // the field scrolls itself into view first
      await tester.ensureVisible(find.text('Save'));
      await settle();
      await tester.tap(find.text('Save'));
      await settle();
      expect(server.edits.single['merchant'], 'Ramesh');
      expect(find.text('Ramesh'), findsWidgets);
      expect(find.text('Add a name'), findsNothing);

      await tester.tap(find.byIcon(Icons.receipt_long_outlined));
      await settle();
      expect(find.text('Search name, UPI ID or note'), findsOneWidget);
      expect(find.text('2 payments'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.person_outline_rounded).last);
      await settle();
      expect(find.text('Not synced yet'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  }
}
