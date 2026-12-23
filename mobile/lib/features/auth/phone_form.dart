import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/http_transport.dart';
import '../../core/phone_number.dart';
import '../../ui/app_colors.dart';
import '../../ui/responsive.dart';
import '../../ui/widgets/brand.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/surfaces.dart';
import 'auth_api.dart';
import 'auth_controller.dart';

/// Step 1 of sign-in (Figma "02 · Sign in – Phone").
class PhoneForm extends StatefulWidget {
  const PhoneForm({super.key, required this.onSent, this.initialPhone});
  final void Function(String phone, SentOtp sent) onSent;
  final String? initialPhone;

  @override
  State<PhoneForm> createState() => _PhoneFormState();
}

class _PhoneFormState extends State<PhoneForm> {
  final _form = GlobalKey<FormState>();
  late final _phone = TextEditingController(text: _localPart(widget.initialPhone));
  bool _busy = false;
  String? _error;

  /// "+919876543210" → "98765 43210" for editing again.
  static String _localPart(String? e164) {
    if (e164 == null) return '';
    if (e164.startsWith('+91') && e164.length == 13) return '${e164.substring(3, 8)} ${e164.substring(8)}';
    return e164;
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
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
    final notice = _error ?? context.watch<AuthController>().notice;
    final short = MediaQuery.sizeOf(context).height < 640;

    return Form(
      key: _form,
      child: ScrollWithFooter(
        content: [
          const Align(alignment: Alignment.centerLeft, child: BrandLockup()),
          SizedBox(height: short ? 32 : 56),
          const PageHeading(
            title: 'Track every rupee,\nautomatically',
            subtitle: Text('Sign in with your mobile number. We’ll send you a 6-digit code.'),
          ),
          const SizedBox(height: 32),
          if (notice != null) ...[
            Text(
              notice,
              style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 16),
          ],
          const FieldLabel('Mobile number'),
          TextFormField(
            key: const Key('phone'),
            controller: _phone,
            enabled: !_busy,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
              LengthLimitingTextInputFormatter(16),
            ],
            onFieldSubmitted: (_) => _submit(),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.6),
            decoration: const InputDecoration(
              hintText: '98765 43210',
              helperText: 'Outside India? Type + and your country code.',
              prefixIcon: _CountryPrefix(),
            ),
            validator: (v) => normalizePhone(v ?? '') == null ? 'Enter a valid mobile number' : null,
          ),
        ],
        footer: [
          const InfoNote(
            icon: Icons.verified_user_outlined,
            text: 'Only bank & UPI SMS are read. Personal messages and OTPs never leave your phone.',
          ),
          const SizedBox(height: 16),
          PrimaryButton(label: 'Send code', busy: _busy, onPressed: _submit),
          const SizedBox(height: 14),
          const Text(
            'By continuing you agree to our Terms & Privacy Policy',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// 🇮🇳 +91 | inside the phone field.
class _CountryPrefix extends StatelessWidget {
  const _CountryPrefix();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 16, right: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                width: 22,
                height: 16,
                child: Column(
                  children: [
                    Expanded(child: Container(color: const Color(0xFFFF9933))),
                    Expanded(
                      child: Container(
                        color: Colors.white,
                        alignment: Alignment.center,
                        child: Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFF000080), width: 0.8),
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: Container(color: const Color(0xFF138808))),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              '+91',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
            const SizedBox(width: 12),
            Container(width: 1, height: 24, color: AppColors.border),
          ],
        ),
      );
}
