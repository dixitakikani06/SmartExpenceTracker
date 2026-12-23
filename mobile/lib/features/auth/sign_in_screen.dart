import 'package:flutter/material.dart';

import '../../ui/widgets/surfaces.dart';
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
        body: DecoratedPage(
          child: SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: sent == null
                  ? PhoneForm(
                      key: const ValueKey('phone'),
                      initialPhone: _phone,
                      onSent: (phone, sent) => setState(() {
                        _phone = phone;
                        _sent = sent;
                      }),
                    )
                  : OtpForm(key: const ValueKey('otp'), phone: _phone!, sent: sent, onChangeNumber: _changeNumber),
            ),
          ),
        ),
      ),
    );
  }
}
