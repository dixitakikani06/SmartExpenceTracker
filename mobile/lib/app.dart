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
import 'features/profile/profile_screen.dart';
import 'features/sms/sms_uploader.dart';
import 'features/sms/sync_service.dart';
import 'features/splash/splash_screen.dart';
import 'features/transactions/transactions_screen.dart';
import 'ui/app_colors.dart';
import 'ui/app_theme.dart';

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
            Provider(
              create: (c) => SyncService(
                c.read<SettingsStore>(),
                c.read<SyncProgress>(),
                SmsUploader(c.read<ApiClient>(), c.read<SettingsStore>().deviceId),
              ),
            ),
            ChangeNotifierProvider(
              create: (c) => DashboardController(c.read<ApiClient>(), c.read<SyncService>(), c.read<SyncProgress>()),
            ),
          ],
          child: _app('signedIn', const HomeShell()),
        ),
    };
  }

  static Widget _app(String stage, Widget home) => MaterialApp(
        key: ValueKey(stage),
        title: 'Smart Expense',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        themeMode: ThemeMode.light,
        // Big system font sizes stay readable without breaking the layout.
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.3)),
            child: child!,
          );
        },
        home: home,
      );
}

/// The signed-in app: Home, Transactions and Profile. A bottom bar on phones,
/// a side rail on tablets and in landscape.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;

  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Transactions'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<DashboardController>().start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back in the app: pick up SMS that arrived meanwhile.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) context.read<DashboardController>().catchUp();
  }

  void _select(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(onOpenTransactions: () => _select(1)),
      // Rebuilt on each visit so the list reflects the latest data.
      _tab == 1 ? const TransactionsScreen() : const SizedBox.shrink(),
      const ProfileScreen(),
    ];
    final body = IndexedStack(index: _tab, children: pages);
    final wide = MediaQuery.sizeOf(context).width >= 840;

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _tab,
              onDestinationSelected: _select,
              labelType: NavigationRailLabelType.all,
              backgroundColor: AppColors.card,
              indicatorColor: AppColors.mintSoft,
              selectedIconTheme: const IconThemeData(color: AppColors.primaryDark),
              selectedLabelTextStyle: const TextStyle(
                fontFamily: AppTheme.font,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: AppColors.primaryDark,
              ),
              unselectedLabelTextStyle: const TextStyle(
                fontFamily: AppTheme.font,
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
              destinations: [
                for (final (icon, selected, label) in _tabs)
                  NavigationRailDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: Text(label)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: _BottomBar(index: _tab, onSelect: _select),
    );
  }
}

/// Bottom navigation as drawn in Figma: mint pill behind the active icon.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.card,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(
              children: [
                for (var i = 0; i < _HomeShellState._tabs.length; i++)
                  Expanded(
                    child: _BarItem(tab: _HomeShellState._tabs[i], active: i == index, onTap: () => onSelect(i)),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _BarItem extends StatelessWidget {
  const _BarItem({required this.tab, required this.active, required this.onTap});
  final (IconData, IconData, String) tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, selected, label) = tab;
    final color = active ? AppColors.primaryDark : AppColors.textSecondary;
    return Semantics(
      selected: active,
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 40,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 56,
              height: 30,
              decoration: BoxDecoration(
                color: active ? AppColors.mintSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(active ? selected : icon, size: 22, color: color),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontSize: 11, fontWeight: active ? FontWeight.w700 : FontWeight.w500, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
