import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../widgets/transaction_tile.dart';

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.child, this.action});
  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
                ?action,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Spent this month, with change vs last month, plus received and net.
class SummaryCards extends StatelessWidget {
  const SummaryCards(this.data, {super.key});
  final MonthlyDashboard data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = data.spendChange;

    return Column(
      children: [
        Card(
          elevation: 0,
          color: theme.colorScheme.primaryContainer,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Spent', style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
                      const SizedBox(height: 4),
                      Text(
                        money(data.totalSpent),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${data.transactionCount} transactions',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                      ),
                    ],
                  ),
                ),
                if (change != null) _ChangeChip(change),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _MiniStat(label: 'Received', value: money(data.totalReceived), color: Colors.green.shade700)),
            const SizedBox(width: 8),
            Expanded(
              child: _MiniStat(
                label: 'Net',
                value: '${data.net >= 0 ? '+' : '−'}${money(data.net.abs())}',
                color: data.net >= 0 ? Colors.green.shade700 : theme.colorScheme.error,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChangeChip extends StatelessWidget {
  const _ChangeChip(this.change);
  final double change;

  @override
  Widget build(BuildContext context) {
    final up = change > 0;
    final color = up ? Colors.red.shade700 : Colors.green.shade700;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(up ? Icons.arrow_upward : Icons.arrow_downward, size: 14, color: color),
              Text('${(change.abs() * 100).toStringAsFixed(0)}%',
                  style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            ],
          ),
          Text('vs last month', style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(value, style: theme.textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Donut of spend by category with a tappable legend.
class CategoryBreakdown extends StatelessWidget {
  const CategoryBreakdown(this.items, {super.key, this.onTap});
  final List<CategoryTotal> items;
  final void Function(String category)? onTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Padding(padding: EdgeInsets.all(16), child: Center(child: Text('No spending this month.')));
    }

    return Column(
      children: [
        SizedBox(
          height: 180,
          child: PieChart(
            PieChartData(
              centerSpaceRadius: 50,
              sectionsSpace: 2,
              sections: [
                for (final c in items)
                  PieChartSectionData(
                    value: c.amount,
                    color: categoryStyle(c.category).color,
                    radius: 34,
                    showTitle: false,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final c in items)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            onTap: onTap == null ? null : () => onTap!(c.category),
            leading: CategoryAvatar(c.category, radius: 16),
            title: Text(c.category),
            subtitle: Text('${c.count} txn · ${c.percent.toStringAsFixed(1)}%'),
            trailing: Text(money(c.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }
}

/// Bar per day of the month.
class DailySpendChart extends StatelessWidget {
  const DailySpendChart(this.days, {super.key});
  final List<DailyTotal> days;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final maxY = days.fold<double>(0, (m, d) => math.max(m, d.spent));

    return SizedBox(
      height: 170,
      child: BarChart(
        BarChartData(
          maxY: maxY == 0 ? 100 : maxY * 1.15,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                getTitlesWidget: (value, meta) {
                  final day = value.toInt();
                  if (day != 1 && day % 5 != 0) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('$day', style: Theme.of(context).textTheme.labelSmall),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => Theme.of(context).colorScheme.inverseSurface,
              getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                '${group.x} · ${money(rod.toY)}',
                TextStyle(color: Theme.of(context).colorScheme.onInverseSurface, fontSize: 12),
              ),
            ),
          ),
          barGroups: [
            for (final d in days)
              BarChartGroupData(
                x: d.date.day,
                barRods: [
                  BarChartRodData(
                    toY: d.spent,
                    color: color,
                    width: 6,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Spent vs received for the last months.
class TrendChart extends StatelessWidget {
  const TrendChart(this.months, {super.key});
  final List<MonthlyTrend> months;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxY = months.fold<double>(0, (m, t) => math.max(m, math.max(t.spent, t.received)));

    return Column(
      children: [
        SizedBox(
          height: 170,
          child: BarChart(
            BarChartData(
              maxY: maxY == 0 ? 100 : maxY * 1.15,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: const AxisTitles(),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    getTitlesWidget: (value, meta) {
                      final i = value.toInt();
                      if (i < 0 || i >= months.length) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(shortMonth(months[i].year, months[i].month),
                            style: Theme.of(context).textTheme.labelSmall),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => scheme.inverseSurface,
                  getTooltipItem: (_, _, rod, rodIndex) => BarTooltipItem(
                    '${rodIndex == 0 ? 'Spent' : 'Received'} ${moneyCompact(rod.toY)}',
                    TextStyle(color: scheme.onInverseSurface, fontSize: 12),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < months.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 3,
                    barRods: [
                      BarChartRodData(toY: months[i].spent, color: scheme.primary, width: 10),
                      BarChartRodData(toY: months[i].received, color: Colors.green.shade400, width: 10),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Legend(color: scheme.primary, label: 'Spent'),
            const SizedBox(width: 16),
            _Legend(color: Colors.green.shade400, label: 'Received'),
          ],
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      );
}

class TopMerchants extends StatelessWidget {
  const TopMerchants(this.items, {super.key});
  final List<MerchantTotal> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const Text('No merchants yet.');
    return Column(
      children: [
        for (final m in items)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CategoryAvatar(m.category, radius: 16),
            title: Text(m.merchant, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${m.count} payment${m.count == 1 ? '' : 's'} · ${m.category}'),
            trailing: Text(money(m.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }
}
