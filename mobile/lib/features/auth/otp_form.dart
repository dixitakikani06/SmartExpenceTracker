import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/http_transport.dart';
import '../../widgets/busy_button.dart';
import 'auth_api.dart';
import 'auth_controller.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Enter the code', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text('Sent by SMS to ${widget.phone}.'),
        TextButton(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: _busy ? null : widget.onChangeNumber,
          child: const Text('Change number'),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _code,
          autofocus: true,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(_length)],
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(letterSpacing: 12),
          decoration: InputDecoration(
            labelText: '6-digit code',
            errorText: _error,
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onChanged: (v) {
            if (v.length == _length) _verify();
          },
        ),
        const SizedBox(height: 24),
        BusyButton(label: 'Verify', busy: _busy, onPressed: _verify),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: _busy || _resendIn > 0 ? null : _resend,
            child: Text(_resendIn > 0 ? 'Resend code in $_resendIn s' : 'Resend code'),
          ),
        ),
      ],
    );
  }
}
