import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_colors.dart';

/// Six code boxes (Figma "OTP / Digit": empty, active, filled). One invisible text
/// field underneath takes the input, so SMS autofill, paste and the keyboard work
/// as usual.
class OtpInput extends StatefulWidget {
  const OtpInput({
    super.key,
    required this.controller,
    required this.onCompleted,
    this.length = 6,
    this.enabled = true,
    this.hasError = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onCompleted;
  final int length;
  final bool enabled;
  final bool hasError;

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _focus.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final code = widget.controller.text;
    return Semantics(
      label: 'Verification code, ${widget.length} digits',
      child: Stack(
        children: [
          Row(
            children: [
              for (var i = 0; i < widget.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: _box(i, code)),
              ],
            ],
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                key: const Key('otp'),
                controller: widget.controller,
                focusNode: _focus,
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                showCursor: false,
                enableInteractiveSelection: false,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(widget.length),
                ],
                decoration: const InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  counterText: '',
                ),
                onChanged: (v) {
                  if (v.length == widget.length) widget.onCompleted(v);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _box(int i, String code) {
    final filled = i < code.length;
    final active = _focus.hasFocus && i == code.length.clamp(0, widget.length - 1) && !filled;
    final error = widget.hasError;

    final border = error
        ? AppColors.error
        : active
            ? AppColors.primary
            : filled
                ? AppColors.mint
                : AppColors.border;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 56),
      child: AspectRatio(
        aspectRatio: 46 / 56,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled && !error ? AppColors.mintSoft : AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: active ? 2 : 1.5),
            boxShadow: active ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.18), spreadRadius: 4)] : null,
          ),
          child: Text(
            filled ? code[i] : (active ? '|' : ''),
            style: TextStyle(
              fontSize: 22,
              fontWeight: active ? FontWeight.w400 : FontWeight.w700,
              color: active ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
