import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../app_colors.dart';
import 'category_tile.dart';

/// One payment: category tile, name, details and the signed amount.
/// Payments the SMS did not name show "Add a name" so the user can fix them.
class TransactionRow extends StatelessWidget {
  const TransactionRow(this.txn, {super.key, this.onTap, this.showDate = true});
  final TransactionModel txn;
  final VoidCallback? onTap;

  /// False inside a list already grouped by day.
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final credit = !txn.isDebit;
    final meta = [
      txn.category,
      txn.channel,
      showDate ? dayTime(txn.occurredAt) : timeOfDay(txn.occurredAt),
    ].join(' · ');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Row(
          children: [
            CategoryTile(txn.category),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          txn.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (txn.needsName) ...[const SizedBox(width: 6), const _AddNameTag()],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${credit ? '+' : '−'}${money(txn.amount)}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: credit ? AppColors.moneyIn : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddNameTag extends StatelessWidget {
  const _AddNameTag();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(6)),
        child: const Text(
          'Add a name',
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
        ),
      );
}

/// The month picker bar: previous, "December 2026", next (disabled in the current month).
class MonthSwitcher extends StatelessWidget {
  const MonthSwitcher({super.key, required this.month, required this.onPrevious, required this.onNext});
  final DateTime month;
  final VoidCallback onPrevious;

  /// Null when [month] is the current month.
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData icon, String tip, VoidCallback? onTap) => Tooltip(
          message: tip,
          child: Material(
            color: onTap == null ? Colors.transparent : AppColors.background,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: SizedBox.square(
                dimension: 40,
                child: Icon(icon, size: 20, color: onTap == null ? AppColors.border : AppColors.textPrimary),
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          arrow(Icons.chevron_left_rounded, 'Previous month', onPrevious),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.calendar_month_outlined, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    monthLabel(month.year, month.month),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          arrow(Icons.chevron_right_rounded, 'Next month', onNext),
        ],
      ),
    );
  }
}
