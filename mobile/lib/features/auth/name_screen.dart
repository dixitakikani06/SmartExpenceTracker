import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/http_transport.dart';
import '../../ui/app_colors.dart';
import '../../ui/responsive.dart';
import '../../ui/widgets/brand.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/surfaces.dart';
import 'auth_controller.dart';

/// Shown once, right after the first sign-in, until the account has a name
/// (Figma "04 · Your name").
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
    final auth = context.read<AuthController>();
    final short = MediaQuery.sizeOf(context).height < 640;

    return Scaffold(
      body: DecoratedPage(
        child: SafeArea(
          child: Form(
            key: _form,
            child: ScrollWithFooter(
              content: [
                Row(
                  children: [
                    TextButton(onPressed: _busy ? null : auth.signOut, child: const Text('Sign out')),
                    const Spacer(),
                    const AppIconTile(size: 36),
                  ],
                ),
                SizedBox(height: short ? 20 : 36),
                const Align(alignment: Alignment.centerLeft, child: IconBadge(Icons.person_outline_rounded)),
                const SizedBox(height: 20),
                const PageHeading(
                  title: 'What should we\ncall you?',
                  subtitle: Text('This shows on your profile. You can change it any time.'),
                ),
                const SizedBox(height: 28),
                const FieldLabel('Full name'),
                TextFormField(
                  key: const Key('name'),
                  controller: _name,
                  autofocus: true,
                  enabled: !_busy,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    hintText: 'e.g. Asha Patel',
                    counterText: '',
                    prefixIcon: const Icon(Icons.person_outline_rounded, color: AppColors.primary),
                    errorText: _error,
                    errorMaxLines: 3,
                  ),
                  validator: _check,
                ),
              ],
              footer: [PrimaryButton(label: 'Get started', busy: _busy, onPressed: _save)],
            ),
          ),
        ),
      ),
    );
  }
}
