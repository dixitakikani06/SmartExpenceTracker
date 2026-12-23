import 'package:flutter/material.dart';

/// Icon and colours for one spending category (the "Category / …" tiles in Figma).
class CategoryStyle {
  const CategoryStyle(this.icon, this.color, this.background);
  final IconData icon;
  final Color color;
  final Color background;
}

const _styles = <String, CategoryStyle>{
  'Food & Dining': CategoryStyle(Icons.restaurant_rounded, Color(0xFFEA580C), Color(0xFFFFEDD5)),
  'Groceries': CategoryStyle(Icons.shopping_cart_outlined, Color(0xFF16A34A), Color(0xFFDCFCE7)),
  'Shopping': CategoryStyle(Icons.shopping_bag_outlined, Color(0xFFDB2777), Color(0xFFFCE7F3)),
  'Transport': CategoryStyle(Icons.directions_car_outlined, Color(0xFF2563EB), Color(0xFFDBEAFE)),
  'Bills & Utilities': CategoryStyle(Icons.bolt_rounded, Color(0xFF0891B2), Color(0xFFCFFAFE)),
  'Entertainment': CategoryStyle(Icons.movie_outlined, Color(0xFF7C3AED), Color(0xFFEDE9FE)),
  'Fuel': CategoryStyle(Icons.local_gas_station_outlined, Color(0xFF92400E), Color(0xFFFEF3C7)),
  'Health': CategoryStyle(Icons.favorite_border_rounded, Color(0xFFDC2626), Color(0xFFFEE2E2)),
  'Income': CategoryStyle(Icons.south_west_rounded, Color(0xFF16A34A), Color(0xFFDCFCE7)),
  'Mobile & Internet': CategoryStyle(Icons.wifi_rounded, Color(0xFF0284C7), Color(0xFFE0F2FE)),
  'Education': CategoryStyle(Icons.school_outlined, Color(0xFF4F46E5), Color(0xFFE0E7FF)),
  'Rent': CategoryStyle(Icons.home_outlined, Color(0xFF9A3412), Color(0xFFFFEDD5)),
  'Travel': CategoryStyle(Icons.flight_takeoff_rounded, Color(0xFF0D9488), Color(0xFFCCFBF1)),
  'EMI & Loans': CategoryStyle(Icons.account_balance_outlined, Color(0xFF475569), Color(0xFFF1F5F9)),
  'Investments': CategoryStyle(Icons.trending_up_rounded, Color(0xFF15803D), Color(0xFFDCFCE7)),
  'Insurance': CategoryStyle(Icons.shield_outlined, Color(0xFF1D4ED8), Color(0xFFDBEAFE)),
  'Cash Withdrawal': CategoryStyle(Icons.local_atm_outlined, Color(0xFF854D0E), Color(0xFFFEF9C3)),
  'Transfers': CategoryStyle(Icons.swap_horiz_rounded, Color(0xFF475569), Color(0xFFF1F5F9)),
  'Refund': CategoryStyle(Icons.undo_rounded, Color(0xFF0F766E), Color(0xFFCCFBF1)),
  'Credit Card Payment': CategoryStyle(Icons.credit_card_rounded, Color(0xFF334155), Color(0xFFE2E8F0)),
  'Other': CategoryStyle(Icons.category_outlined, Color(0xFF64748B), Color(0xFFF1F5F9)),
};

CategoryStyle categoryStyle(String category) => _styles[category] ?? _styles['Other']!;

/// The rounded coloured square with the category icon.
class CategoryTile extends StatelessWidget {
  const CategoryTile(this.category, {super.key, this.size = 44});
  final String category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = categoryStyle(category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: s.background, borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(s.icon, color: s.color, size: size * 0.5),
    );
  }
}
