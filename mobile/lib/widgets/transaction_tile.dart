import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/models.dart';

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar(this.category, {super.key, this.radius = 20});
  final String category;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final s = categoryStyle(category);
    return CircleAvatar(
      radius: radius,
      backgroundColor: s.color.withValues(alpha: 0.14),
      child: Icon(s.icon, color: s.color, size: radius),
    );
  }
}

class TransactionTile extends StatelessWidget {
  const TransactionTile(this.txn, {super.key, this.onTap});
  final TransactionModel txn;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final credit = !txn.isDebit;
    final subtitle = [
      txn.category,
      dayTime(txn.occurredAt),
      if (txn.accountLast4 != null) '••${txn.accountLast4}',
    ].join(' · ');

    return ListTile(
      onTap: onTap,
      leading: CategoryAvatar(txn.category),
      title: Text(txn.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(
        '${credit ? '+' : '−'}${moneyExact(txn.amount)}',
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: credit ? Colors.green.shade700 : theme.colorScheme.onSurface,
        ),
      ),
    );
  }
}
