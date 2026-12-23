import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/http_transport.dart';
import '../../core/phone_number.dart';
import '../../widgets/busy_button.dart';
import 'auth_api.dart';
import 'auth_controller.dart';

class PhoneForm extends StatefulWidget {
  const PhoneForm({super.key, required this.onSent, this.initialPhone});
  final void Function(String phone, SentOtp sent) onSent;
  final String? initialPhone;

  @override
  State<PhoneForm> createState() => _PhoneFormState();
}

class _PhoneFormState extends State<PhoneForm> {
  final _form = GlobalKey<FormState>();
  late final _phone = TextEditingController(text: widget.initialPhone ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthController>();
    final phone = normalizePhone(_phone.text)!;
    try {
      final sent = await auth.sendOtp(phone);
      if (mounted) widget.onSent(phone, sent);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notice = _error ?? context.watch<AuthController>().notice;

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.account_balance_wallet_outlined, size: 48, color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text('Sign in', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text('We will send a 6-digit code to your mobile number.'),
          const SizedBox(height: 24),
          if (notice != null) ...[
            Text(notice, style: TextStyle(color: theme.colorScheme.error)),
            const SizedBox(height: 16),
          ],
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: 'Mobile number',
              hintText: '98765 43210',
              helperText: 'Outside India, start with + and your country code',
              prefixIcon: Icon(Icons.phone_outlined),
              border: OutlineInputBorder(),
            ),
            validator: (v) => normalizePhone(v ?? '') == null ? 'Enter a valid mobile number' : null,
          ),
          const SizedBox(height: 24),
          BusyButton(label: 'Send code', busy: _busy, onPressed: _submit),
        ],
      ),
    );
  }
}
