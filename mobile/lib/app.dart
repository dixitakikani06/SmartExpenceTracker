import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/settings_store.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/name_screen.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/auth/unlock_screen.dart';
import 'features/dashboard/dashboard_controller.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/sms/sync_service.dart';
import 'features/splash/splash_screen.dart';
import 'features/transactions/transactions_screen.dart';

class ExpenseTrackerApp extends StatefulWidget {
  const ExpenseTrackerApp({super.key});

  @override
  State<ExpenseTrackerApp> createState() => _ExpenseTrackerAppState();
}

class _ExpenseTrackerAppState extends State<ExpenseTrackerApp> {
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(SplashScreen.minimumTime, () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final (status, userId, needsName) = context.select<AuthController, (AuthStatus, String?, bool)>(
      (a) => (a.status, a.user?.id, a.needsName),
    );

    // Each state gets its own MaterialApp, so signing out also closes any open page or sheet.
    if (!_splashDone || status == AuthStatus.starting) return _app('splash', const SplashScreen());
    return switch (status) {
      AuthStatus.starting => _app('splash', const SplashScreen()),
      AuthStatus.signedOut => _app('signedOut', const SignInScreen()),
      AuthStatus.locked => _app('locked', const UnlockScreen()),
      AuthStatus.signedIn when needsName => _app('name', const NameScreen()),
      AuthStatus.signedIn => MultiProvider(
          key: ValueKey(userId), // nothing carries over from one user to the next
          providers: [
            Provider(create: (c) => c.read<SettingsStore>().syncProgressFor(userId!)),
            ChangeNotifierProvider(
              create: (c) => DashboardController(
                c.read<ApiClient>(),
                SyncService(c.read<SettingsStore>(), c.read<SyncProgress>(), c.read<ApiClient>()),
              ),
            ),
          ],
          child: _app('signedIn', const HomeShell()),
        ),
    };
  }

  static Widget _app(String stage, Widget home) {
    ThemeData theme(Brightness b) => ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00796B), brightness: b),
        );

    return MaterialApp(
      key: ValueKey(stage),
      title: 'Expense Tracker',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: home,
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          const DashboardScreen(),
          // Rebuilt on each visit so the list reflects the latest sync.
          _tab == 1 ? const TransactionsScreen() : const SizedBox.shrink(),
          _tab == 2 ? const SettingsScreen() : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.pie_chart_outline), selectedIcon: Icon(Icons.pie_chart), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.list_alt_outlined), selectedIcon: Icon(Icons.list_alt), label: 'Transactions'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}
