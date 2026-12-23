import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/http_transport.dart';
import '../../widgets/busy_button.dart';
import 'auth_controller.dart';

/// Shown once, right after the first sign-in, until the account has a name.
class NameScreen extends StatefulWidget {
  const NameScreen({super.key});

  @override
  State<NameScreen> createState() => _NameScreenState();
}

class _NameScreenState extends State<NameScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // On success the app moves on to the dashboard by itself.
      await context.read<AuthController>().updateProfile(fullName: _name.text.trim());
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String? _check(String? v) {
    final name = v?.trim() ?? '';
    if (name.isEmpty) return 'Enter your name';
    if (name.length > 100) return 'Keep it under 100 characters';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.read<AuthController>();

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(onPressed: _busy ? null : auth.signOut, child: const Text('Sign out')),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.waving_hand_outlined, size: 48, color: theme.colorScheme.primary),
                    const SizedBox(height: 16),
                    Text('Welcome!', style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    const Text('What should we call you? You can change this later in your profile.'),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _name,
                      autofocus: true,
                      enabled: !_busy,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _save(),
                      decoration: InputDecoration(
                        labelText: 'Your name',
                        prefixIcon: const Icon(Icons.person_outline),
                        errorText: _error,
                        errorMaxLines: 3,
                        border: const OutlineInputBorder(),
                      ),
                      validator: _check,
                    ),
                    const SizedBox(height: 24),
                    BusyButton(label: 'Continue', busy: _busy, onPressed: _save),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
