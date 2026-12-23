import 'package:flutter/material.dart';

import 'auth_api.dart';
import 'otp_form.dart';
import 'phone_form.dart';

/// Sign-in in two steps: phone number, then the code sent to it.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  String? _phone;
  SentOtp? _sent;

  void _changeNumber() => setState(() => _sent = null);

  @override
  Widget build(BuildContext context) {
    final sent = _sent;
    return PopScope(
      canPop: sent == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _changeNumber();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: sent == null
                    ? PhoneForm(
                        initialPhone: _phone,
                        onSent: (phone, sent) => setState(() {
                          _phone = phone;
                          _sent = sent;
                        }),
                      )
                    : OtpForm(phone: _phone!, sent: sent, onChangeNumber: _changeNumber),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
