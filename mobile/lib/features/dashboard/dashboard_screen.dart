import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../transactions/transaction_editor.dart';
import '../transactions/transactions_screen.dart';
import '../../widgets/transaction_tile.dart';
import 'dashboard_controller.dart';
import 'dashboard_widgets.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DashboardController>().load();
    });
  }

  Future<void> _sync() async {
    final message = await context.read<DashboardController>().syncSms();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _openTransactions({String? category}) {
    final c = context.read<DashboardController>();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TransactionsScreen(month: c.month, category: category, standalone: true),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DashboardController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expenses'),
        actions: [
          if (c.syncing)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            IconButton(
              tooltip: 'Sync SMS',
              icon: const Icon(Icons.sync),
              onPressed: _sync,
            ),
        ],
        bottom: c.syncStatus == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(28),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(c.syncStatus!, style: Theme.of(context).textTheme.bodySmall),
                ),
              ),
      ),
      body: RefreshIndicator(
        onRefresh: c.load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            _MonthBar(controller: c),
            if (c.error != null) _ErrorBox(message: c.error!, onRetry: c.load),
            if (c.data == null && c.loading)
              const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
            if (c.data case final data?) ...[
              if (data.transactionCount == 0)
                _EmptyMonth(onSync: c.syncing ? null : _sync)
              else ...[
                SummaryCards(data),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Where it went',
                  child: CategoryBreakdown(data.spendByCategory,
                      onTap: (category) => _openTransactions(category: category)),
                ),
                const SizedBox(height: 12),
                SectionCard(title: 'Daily spend', child: DailySpendChart(data.daily)),
                const SizedBox(height: 12),
                SectionCard(title: 'Top merchants', child: TopMerchants(data.topMerchants)),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Recent',
                  action: TextButton(onPressed: _openTransactions, child: const Text('See all')),
                  child: Column(
                    children: [
                      for (final t in data.recent)
                        TransactionTile(t, onTap: () async {
                          final changed = await showTransactionEditor(context, t);
                          if (changed && context.mounted) await context.read<DashboardController>().load();
                        }),
                    ],
                  ),
                ),
              ],
              if (c.trend.isNotEmpty) ...[
                const SizedBox(height: 12),
                SectionCard(title: 'Last 6 months', child: TrendChart(c.trend)),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({required this.controller});
  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final m = controller.month;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          IconButton(icon: const Icon(Icons.chevron_left), onPressed: controller.previousMonth),
          Expanded(
            child: Text(monthLabel(m.year, m.month),
                textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: controller.isCurrentMonth ? null : controller.nextMonth,
          ),
        ],
      ),
    );
  }
}


class _EmptyMonth extends StatelessWidget {
  const _EmptyMonth({required this.onSync});
  final VoidCallback? onSync;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            const Icon(Icons.receipt_long_outlined, size: 56),
            const SizedBox(height: 12),
            const Text('No transactions this month yet.'),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: onSync, icon: const Icon(Icons.sync), label: const Text('Sync SMS')),
          ],
        ),
      );
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: ListTile(
        leading: Icon(Icons.error_outline, color: scheme.onErrorContainer),
        title: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
        trailing: TextButton(onPressed: onRetry, child: const Text('Retry')),
      ),
    );
  }
}
