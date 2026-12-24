import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../ui/app_colors.dart';
import '../../ui/responsive.dart';
import '../../ui/widgets/brand.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/surfaces.dart';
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
  Widget build(BuildContext context) => Scaffold(
        body: DecoratedPage(
          child: SafeArea(
            child: ScrollWithFooter(
              content: [
                const SizedBox(height: 48),
                const Center(child: BrandLockup(iconSize: 96, vertical: true)),
                const SizedBox(height: 48),
                const Center(child: IconBadge(Icons.fingerprint_rounded, size: 72)),
                const SizedBox(height: 20),
                Text('Welcome back', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(
                  _message ?? 'Use your fingerprint or face to open the app.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: _message == null ? AppColors.textSecondary : AppColors.error),
                ),
              ],
              footer: [
                PrimaryButton(label: 'Unlock', busy: _busy, onPressed: _unlock, showArrow: false),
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
