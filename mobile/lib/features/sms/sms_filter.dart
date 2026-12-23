import 'sms_reader.dart';

/// Decides on the phone which SMS may leave it. Only messages from business
/// sender IDs (banks, UPI apps) that mention an amount and a money verb are sent.
/// Personal chats and OTPs never leave the device. The server checks again.
class SmsFilter {
  // "VM-HDFCBK", "AD-SBIUPI-S", "JD-ICICIT-T" or a bare header like "HDFCBK".
  static final _businessSender = RegExp(r'^(?:[A-Z]{2}-)?[A-Z0-9]{5,9}(?:-[A-Z])?$', caseSensitive: false);

  static final _amount = RegExp(
    r'(?:\brs\.?|\binr|₹)\s*[0-9]|\b(?:debited|credited)\s+(?:by|with|for)\s+[0-9]',
    caseSensitive: false,
  );

  static final _moneyVerb = RegExp(
    r'\b(?:debited|credited|spent|sent|paid|received|withdrawn|deposited|purchase|refund(?:ed)?|reversed|txn|transaction)\b',
    caseSensitive: false,
  );

  // An actual code next to "OTP" — not the "never share your OTP" line banks add to real debits.
  static final _otpCode = RegExp(
    r'\b(?:otp|one[\s-]?time[\s-]?password|verification code|password)\b.{0,60}?\b[0-9]{4,8}\b'
    r'|\b[0-9]{4,8}\b.{0,60}?\b(?:otp|one[\s-]?time[\s-]?password|verification code)\b',
    caseSensitive: false,
  );

  static final _completed = RegExp(
    r'\b(?:debited|credited|spent|withdrawn|deposited)\b',
    caseSensitive: false,
  );

  static bool _isOtp(String body) => _otpCode.hasMatch(body) && !_completed.hasMatch(body);

  static bool isBusinessSender(String sender) {
    final s = sender.trim();
    // Phone numbers are people, not banks.
    if (RegExp(r'^\+?[0-9\s-]+$').hasMatch(s)) return false;
    return _businessSender.hasMatch(s);
  }

  static bool isLikelyTransaction(InboxSms sms) =>
      isBusinessSender(sms.sender) &&
      _amount.hasMatch(sms.body) &&
      _moneyVerb.hasMatch(sms.body) &&
      !_isOtp(sms.body);
}
