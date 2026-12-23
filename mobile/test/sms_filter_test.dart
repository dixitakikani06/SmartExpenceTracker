import 'package:expense_tracker/features/sms/sms_filter.dart';
import 'package:expense_tracker/features/sms/sms_reader.dart';
import 'package:flutter_test/flutter_test.dart';

InboxSms sms(String sender, String body) => InboxSms(id: 1, sender: sender, body: body, receivedAt: DateTime(2026, 12, 15));

void main() {
  group('SmsFilter', () {
    test('keeps bank debit and credit messages', () {
      expect(SmsFilter.isLikelyTransaction(sms('VM-HDFCBK',
          'Sent Rs.250.00 From HDFC Bank A/C *1234 To SWIGGY On 15/12/26 Ref 634512345678')), isTrue);
      expect(SmsFilter.isLikelyTransaction(sms('AD-SBIUPI-S',
          'Dear UPI user A/C X1234 debited by 1450.5 on date 15Dec26 trf to DMART AVENUE Refno 634598765432')), isTrue);
      expect(SmsFilter.isLikelyTransaction(sms('JD-ICICIT-T',
          'Rs 500.00 credited to your a/c XX123 from VPA 9876543210@ybl')), isTrue);
    });

    test('keeps a debit that only warns about OTPs', () {
      expect(SmsFilter.isLikelyTransaction(sms('AX-IDFCFB-S',
          'Rs.640.00 debited from A/c XX7788 to blinkit@ybl. UPI Ref 634500004444. Never share your OTP/PIN.')), isTrue);
    });

    test('drops OTPs, personal chats and promos', () {
      expect(SmsFilter.isLikelyTransaction(sms('VM-HDFCBK',
          '482913 is the OTP for txn of INR 2,500.00 at AMAZON. Do not share.')), isFalse);
      expect(SmsFilter.isLikelyTransaction(sms('+919876543210', 'Sent you Rs 500 for dinner, paid via gpay')), isFalse);
      expect(SmsFilter.isLikelyTransaction(sms('VM-AIRTEL', 'Recharge with Rs 299 and enjoy unlimited calls!')), isFalse);
    });
  });
}
