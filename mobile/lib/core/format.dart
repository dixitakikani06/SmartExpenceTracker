import 'package:intl/intl.dart';

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inrExact = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _compact = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

String money(double v) => _inr.format(v);
String moneyExact(double v) => _inrExact.format(v);
String moneyCompact(double v) => _compact.format(v);

String monthLabel(int year, int month) => DateFormat('MMMM yyyy').format(DateTime(year, month));
String monthName(int year, int month) => DateFormat('MMMM').format(DateTime(year, month));
String shortMonth(int year, int month) => DateFormat('MMM').format(DateTime(year, month));
String dayTime(DateTime d) => DateFormat('d MMM, h:mm a').format(d);
String timeOfDay(DateTime d) => DateFormat('h:mm a').format(d);

/// "Today", "Yesterday" or "Mon, 21 Dec".
String dayLabel(DateTime d, {DateTime? now}) {
  final today = _dateOnly(now ?? DateTime.now());
  final day = _dateOnly(d);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return DateFormat('EEE, d MMM').format(d);
}

/// "just now", "5 min ago", "3 h ago", or a date.
String timeAgo(DateTime d, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  return dayTime(d);
}

/// "Good morning" / "Good afternoon" / "Good evening".
String greeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}

/// Fallback list for when the server's category list has not loaded yet.
const knownCategories = [
  'Groceries',
  'Food & Dining',
  'Shopping',
  'Transport',
  'Fuel',
  'Bills & Utilities',
  'Mobile & Internet',
  'Entertainment',
  'Health',
  'Education',
  'Rent',
  'Travel',
  'EMI & Loans',
  'Investments',
  'Insurance',
  'Cash Withdrawal',
  'Transfers',
  'Income',
  'Refund',
  'Credit Card Payment',
  'Other',
];

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
