import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/http_transport.dart';
import '../../ui/app_colors.dart';
import '../../ui/responsive.dart';
import '../../ui/widgets/brand.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/otp_input.dart';
import '../../ui/widgets/surfaces.dart';
import 'auth_api.dart';
import 'auth_controller.dart';

/// Step 2 of sign-in (Figma "03 · Verify – OTP").
class OtpForm extends StatefulWidget {
  const OtpForm({super.key, required this.phone, required this.sent, required this.onChangeNumber});
  final String phone;
  final SentOtp sent;
  final VoidCallback onChangeNumber;

  @override
  State<OtpForm> createState() => _OtpFormState();
}

class _OtpFormState extends State<OtpForm> {
  static const _length = 6;

  late final _code = TextEditingController(text: widget.sent.developmentCode ?? '');
  Timer? _ticker;
  int _resendIn = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startCountdown(widget.sent.resendAfter);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCountdown(Duration wait) {
    _ticker?.cancel();
    _resendIn = wait.inSeconds;
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  /// "+919876543210" → "+91 98765 43210".
  static String _pretty(String phone) =>
      phone.startsWith('+91') && phone.length == 13 ? '+91 ${phone.substring(3, 8)} ${phone.substring(8)}' : phone;

  /// Runs [action] with the buttons disabled and shows its error, if any.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_code.text.length != _length) {
      setState(() => _error = 'Enter all $_length digits.');
      return;
    }
    await _run(() async {
      try {
        await context.read<AuthController>().verifyOtp(widget.phone, _code.text);
      } on ApiException catch (e) {
        if (e.statusCode != null && mounted) _code.clear(); // wrong code; keep it after a network error
        rethrow;
      }
    });
  }

  Future<void> _resend() => _run(() async {
        final sent = await context.read<AuthController>().sendOtp(widget.phone);
        if (!mounted) return;
        _code.text = sent.developmentCode ?? '';
        _startCountdown(sent.resendAfter);
      });

  String get _countdown => '00:${_resendIn.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final short = MediaQuery.sizeOf(context).height < 640;

    return ScrollWithFooter(
      content: [
        Row(
          children: [
            AppBackButton(onPressed: _busy ? null : widget.onChangeNumber),
            const Spacer(),
            const AppIconTile(size: 36),
          ],
        ),
        SizedBox(height: short ? 20 : 36),
        const Align(alignment: Alignment.centerLeft, child: IconBadge(Icons.sms_outlined)),
        const SizedBox(height: 20),
        PageHeading(
          title: 'Verify your number',
          subtitle: Text.rich(
            TextSpan(
              text: 'Enter the 6-digit code sent to\n',
              children: [
                TextSpan(
                  text: _pretty(widget.phone),
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36)),
            onPressed: _busy ? null : widget.onChangeNumber,
            child: const Text('Change number'),
          ),
        ),
        const SizedBox(height: 20),
        OtpInput(
          controller: _code,
          length: _length,
          enabled: !_busy,
          hasError: _error != null,
          onCompleted: (_) => _verify(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w500),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Didn’t get it?', style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
            TextButton(
              onPressed: _busy || _resendIn > 0 ? null : _resend,
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
              child: Text(_resendIn > 0 ? 'Resend in $_countdown' : 'Resend code'),
            ),
          ],
        ),
      ],
      footer: [
        PrimaryButton(label: 'Verify & continue', busy: _busy, onPressed: _verify),
        const SizedBox(height: 14),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.schedule_rounded, size: 14, color: AppColors.textSecondary),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                'We’ll fill the code in automatically when it arrives',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
