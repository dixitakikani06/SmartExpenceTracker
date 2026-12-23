import 'package:expense_tracker/core/phone_number.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizePhone', () {
    for (final s in ['9876543210', '98765 43210', '09876543210', '919876543210', '+91 98765-43210']) {
      expect(normalizePhone(s), '+919876543210', reason: s);
    }
    expect(normalizePhone('+1 (415) 555-0123'), '+14155550123');
    for (final s in ['', '12345', '1234567890', '+911234567890', 'abc']) {
      expect(normalizePhone(s), isNull, reason: s);
    }
  });
}
