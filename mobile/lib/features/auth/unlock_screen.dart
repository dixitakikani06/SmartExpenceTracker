import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/busy_button.dart';
import 'auth_controller.dart';

/// Asks for a fingerprint or face before opening a saved session.
class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key});

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final message = await context.read<AuthController>().unlock();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.fingerprint, size: 72, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text('Expense Tracker is locked', style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(_message ?? 'Use your fingerprint or face to open it.', textAlign: TextAlign.center),
              const SizedBox(height: 24),
              BusyButton(label: 'Unlock', busy: _busy, onPressed: _unlock),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : context.read<AuthController>().signOut,
                child: const Text('Use phone number instead'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
