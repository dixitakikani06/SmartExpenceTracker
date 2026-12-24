import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/http_transport.dart';
import '../../core/settings_store.dart';
import '../../ui/app_colors.dart';
import '../../ui/responsive.dart';
import '../../ui/widgets/surfaces.dart';
import '../auth/auth_controller.dart';
import '../dashboard/dashboard_controller.dart';
import 'edit_profile_screen.dart';
import 'profile_avatar.dart';

/// Profile tab (Figma "08 · Profile"): account, security, SMS sync and sign out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final AuthController _auth = context.read<AuthController>();
  bool _busy = false;
  bool _canUseBiometrics = false;

  @override
  void initState() {
    super.initState();
    _auth.canUseBiometrics().then((v) {
      if (mounted) setState(() => _canUseBiometrics = v);
    });
  }

  void _show(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _setBiometric(bool on) async {
    if (_busy) return;
    setState(() => _busy = true);
    String message;
    try {
      message = await _auth.setBiometric(on) ??
          (on ? 'Fingerprint or face unlock is on.' : 'Fingerprint or face unlock is off.');
    } on ApiException catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _show(message);
  }

  Future<void> _reread(int lookbackDays) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Read SMS again?'),
        content: Text(
          'The next sync reads the last ${_range(lookbackDays)} again. '
          'Payments already saved are skipped, so nothing is counted twice.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Read again')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<SyncProgress>().reset();
    if (!mounted) return;
    _show(await context.read<DashboardController>().syncSms());
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('Your payments stay saved. You will need a new code to sign in again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok == true) await _auth.signOut();
  }

  static String _range(int days) => switch (days) {
        30 => '30 days',
        90 => '3 months',
        180 => '6 months',
        _ => '1 year',
      };

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final settings = context.watch<SettingsStore>();
    final dashboard = context.watch<DashboardController>();
    final user = auth.user;
    if (user == null) return const SizedBox.shrink(); // signing out

    final lastRun = dashboard.lastSyncedAt;
    final pad = Breakpoints.horizontalPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      body: DecoratedPage(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(pad, 16, pad, 32),
            children: [
              MaxWidth(
                maxWidth: 640,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Profile', style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 16),
                    AppCard(
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => const EditProfileScreen())),
                      child: Row(
                        children: [
                          ProfileAvatar(user, radius: 30),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.fullName ?? 'Add your name',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  user.email == null ? user.phoneNumber : '${user.phoneNumber} · ${user.email}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.edit_outlined, size: 20, color: AppColors.primary),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const SectionHeader('Security'),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const _RowIcon(Icons.fingerprint_rounded),
                        title: const Text('Fingerprint or face unlock', style: _title),
                        subtitle: Text(
                          _canUseBiometrics || auth.biometricOn
                              ? 'Asked each time you open the app'
                              : 'Set up a fingerprint or face in your phone settings first',
                          style: _subtitle,
                        ),
                        value: auth.biometricOn,
                        onChanged: _busy || !(_canUseBiometrics || auth.biometricOn) ? null : _setBiometric,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const SectionHeader('SMS sync'),
                    AppCard(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const _RowIcon(Icons.bolt_rounded),
                            title: Text(dashboard.hasSynced ? 'Live sync is on' : 'Not synced yet', style: _title),
                            subtitle: Text(
                              dashboard.hasSynced
                                  ? 'New bank SMS are saved the moment they arrive.'
                                  : 'Read your bank SMS once from the Home tab to start.',
                              style: _subtitle,
                            ),
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const _RowIcon(Icons.history_rounded),
                            title: const Text('Last checked', style: _title),
                            subtitle: Text(lastRun == null ? 'Never' : timeAgo(lastRun), style: _subtitle),
                            trailing: TextButton(
                              onPressed: dashboard.syncing ? null : () => _reread(settings.lookbackDays),
                              child: const Text('Read again'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text('How far back the first read goes', style: _subtitle),
                          const SizedBox(height: 8),
                          SegmentedButton<int>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(value: 30, label: Text('30 d')),
                              ButtonSegment(value: 90, label: Text('3 mo')),
                              ButtonSegment(value: 180, label: Text('6 mo')),
                              ButtonSegment(value: 365, label: Text('1 yr')),
                            ],
                            selected: {settings.lookbackDays},
                            onSelectionChanged: (s) => settings.setLookbackDays(s.first),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const InfoNote(
                      icon: Icons.privacy_tip_outlined,
                      text: 'Only SMS from bank and UPI senders that mention an amount leave your phone. '
                          'Personal messages and OTPs are never uploaded.',
                    ),
                    const SizedBox(height: 24),
                    AppCard(
                      onTap: _signOut,
                      child: const Row(
                        children: [
                          Icon(Icons.logout_rounded, color: AppColors.error),
                          SizedBox(width: 14),
                          Text(
                            'Sign out',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.error),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _title = TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary);
const _subtitle = TextStyle(fontSize: 12, color: AppColors.textSecondary);

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: AppColors.mintSoft, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: AppColors.primaryDark, size: 20),
      );
}
