import 'package:expense_tracker/core/settings_store.dart';
import 'package:expense_tracker/features/auth/auth_controller.dart';
import 'package:expense_tracker/features/auth/sign_in_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_server.dart';

void main() {
  testWidgets('phone, wrong code, right code', (tester) async {
    TestApp.clearStorage();
    final app = (await tester.runAsync(() => TestApp.launch(FakeServer(), FakeBiometrics())))!;

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsStore>.value(value: app.settings),
        ChangeNotifierProvider<AuthController>.value(value: app.auth),
      ],
      child: const MaterialApp(home: SignInScreen()),
    ));

    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await tester.tap(find.text('Send code'));
    await tester.pump();
    expect(find.text('Enter a valid mobile number'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('phone')), '98765 43210');
    await tester.tap(find.text('Send code'));
    await settle();
    expect(find.textContaining('+91 98765 43210', findRichText: true), findsOneWidget);
    expect(find.textContaining('Resend in'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('otp')), '000000'); // submits by itself
    await settle();
    expect(find.text('Wrong code. 4 attempts left.'), findsOneWidget);

    await tester.pump(const Duration(seconds: 61));
    expect(find.text('Resend code'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('otp')), '123456');
    await settle();
    expect(app.auth.status, AuthStatus.signedIn);

    await tester.pumpWidget(const SizedBox());
  });
}
