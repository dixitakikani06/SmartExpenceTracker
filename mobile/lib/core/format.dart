import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inrExact = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _compact = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

String money(double v) => _inr.format(v);
String moneyExact(double v) => _inrExact.format(v);
String moneyCompact(double v) => _compact.format(v);

String monthLabel(int year, int month) => DateFormat('MMMM yyyy').format(DateTime(year, month));
String shortMonth(int year, int month) => DateFormat('MMM').format(DateTime(year, month));
String dayTime(DateTime d) => DateFormat('d MMM, h:mm a').format(d);
String dayLabel(DateTime d) => DateFormat('EEE, d MMM').format(d);

class CategoryStyle {
  const CategoryStyle(this.icon, this.color);
  final IconData icon;
  final Color color;
}

const _styles = <String, CategoryStyle>{
  'Groceries': CategoryStyle(Icons.local_grocery_store_outlined, Color(0xFF2E7D32)),
  'Food & Dining': CategoryStyle(Icons.restaurant_outlined, Color(0xFFE65100)),
  'Shopping': CategoryStyle(Icons.shopping_bag_outlined, Color(0xFF6A1B9A)),
  'Transport': CategoryStyle(Icons.directions_car_outlined, Color(0xFF1565C0)),
  'Fuel': CategoryStyle(Icons.local_gas_station_outlined, Color(0xFF4E342E)),
  'Bills & Utilities': CategoryStyle(Icons.receipt_long_outlined, Color(0xFF00838F)),
  'Mobile & Internet': CategoryStyle(Icons.wifi_outlined, Color(0xFF0277BD)),
  'Entertainment': CategoryStyle(Icons.movie_outlined, Color(0xFFC2185B)),
  'Health': CategoryStyle(Icons.local_hospital_outlined, Color(0xFFD32F2F)),
  'Education': CategoryStyle(Icons.school_outlined, Color(0xFF3949AB)),
  'Rent': CategoryStyle(Icons.home_outlined, Color(0xFF5D4037)),
  'Travel': CategoryStyle(Icons.flight_outlined, Color(0xFF00897B)),
  'EMI & Loans': CategoryStyle(Icons.account_balance_outlined, Color(0xFF546E7A)),
  'Investments': CategoryStyle(Icons.trending_up, Color(0xFF558B2F)),
  'Insurance': CategoryStyle(Icons.shield_outlined, Color(0xFF283593)),
  'Cash Withdrawal': CategoryStyle(Icons.atm_outlined, Color(0xFF795548)),
  'Transfers': CategoryStyle(Icons.swap_horiz, Color(0xFF607D8B)),
  'Income': CategoryStyle(Icons.payments_outlined, Color(0xFF1B5E20)),
  'Refund': CategoryStyle(Icons.undo, Color(0xFF00695C)),
  'Credit Card Payment': CategoryStyle(Icons.credit_card, Color(0xFF455A64)),
  'Other': CategoryStyle(Icons.category_outlined, Color(0xFF9E9E9E)),
};

CategoryStyle categoryStyle(String category) => _styles[category] ?? _styles['Other']!;

/// Fallback list for when the server's category list has not loaded yet.
const knownCategories = [
  'Groceries', 'Food & Dining', 'Shopping', 'Transport', 'Fuel', 'Bills & Utilities', 'Mobile & Internet',
  'Entertainment', 'Health', 'Education', 'Rent', 'Travel', 'EMI & Loans', 'Investments', 'Insurance',
  'Cash Withdrawal', 'Transfers', 'Income', 'Refund', 'Credit Card Payment', 'Other',
];
