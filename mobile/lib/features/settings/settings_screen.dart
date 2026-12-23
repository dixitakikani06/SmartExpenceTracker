import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/settings_store.dart';
import '../auth/auth_controller.dart';
import '../profile/profile_avatar.dart';
import '../profile/profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final SyncProgress _progress = context.read<SyncProgress>();

  Future<void> _resetSync(int lookbackDays) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Re-read SMS?'),
        content: Text('The next sync reads the last $lookbackDays days again. '
            'Messages already on the server are skipped, so nothing is counted twice.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reset')),
        ],
      ),
    );
    if (ok != true) return;
    await _progress.reset();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final user = context.watch<AuthController>().user;
    final lastSms = _progress.lastSms;
    final lastRun = _progress.lastRun;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (user != null)
            Card(
              child: ListTile(
                leading: ProfileAvatar(user),
                title: Text(user.displayName),
                subtitle: Text(user.fullName == null ? 'Add your name' : user.phoneNumber),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen())),
              ),
            ),
          const SizedBox(height: 24),
          Text('First sync', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 30, label: Text('30 days')),
              ButtonSegment(value: 90, label: Text('90 days')),
              ButtonSegment(value: 180, label: Text('6 months')),
              ButtonSegment(value: 365, label: Text('1 year')),
            ],
            selected: {settings.lookbackDays},
            onSelectionChanged: (s) => settings.setLookbackDays(s.first),
          ),
          const Divider(height: 40),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: const Text('Last sync'),
            subtitle: Text(lastRun == null
                ? 'Never'
                : '${dayTime(lastRun)} · newest SMS ${lastSms == null ? '-' : dayTime(lastSms)}'),
            trailing: TextButton(onPressed: () => _resetSync(settings.lookbackDays), child: const Text('Re-read')),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.privacy_tip_outlined),
            title: Text('What leaves your phone'),
            subtitle: Text('Only SMS from bank / UPI sender IDs that mention an amount. '
                'Personal messages and OTPs are never uploaded.'),
          ),
        ],
      ),
    );
  }
}
