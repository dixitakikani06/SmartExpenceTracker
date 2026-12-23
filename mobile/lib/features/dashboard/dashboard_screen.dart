import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../ui/app_colors.dart';
import '../../ui/responsive.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/category_tile.dart';
import '../../ui/widgets/charts.dart';
import '../../ui/widgets/surfaces.dart';
import '../../ui/widgets/transaction_row.dart';
import '../auth/auth_controller.dart';
import '../profile/profile_avatar.dart';
import '../transactions/transaction_editor.dart';
import '../transactions/transactions_screen.dart';
import 'dashboard_controller.dart';

/// Home tab (Figma "05 · Home"): the month's spend, where it went, and recent payments.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.onOpenTransactions});

  /// Switches to the Transactions tab.
  final VoidCallback onOpenTransactions;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final DashboardController _controller = context.read<DashboardController>();
  StreamSubscription<String>? _notices;

  @override
  void initState() {
    super.initState();
    _notices = _controller.notices.listen(_show);
  }

  @override
  void dispose() {
    _notices?.cancel();
    super.dispose();
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _sync() async => _show(await _controller.syncSms());

  Future<void> _edit(TransactionModel txn) async {
    if (await showTransactionEditor(context, txn)) await _controller.load();
  }

  void _openCategory(String category) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TransactionsScreen(month: _controller.month, category: category, standalone: true),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DashboardController>();
    final data = c.data;

    return Scaffold(
      body: DecoratedPage(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: c.load,
            child: LayoutBuilder(
              builder: (context, box) {
                final pad = Breakpoints.horizontalPadding(box.maxWidth);
                final wide = box.maxWidth >= Breakpoints.twoColumns;

                final top = <Widget>[
                  _Header(syncing: c.syncing, onSync: _sync),
                  const SizedBox(height: 20),
                  MonthSwitcher(
                    month: c.month,
                    onPrevious: c.previousMonth,
                    onNext: c.isCurrentMonth ? null : c.nextMonth,
                  ),
                  const SizedBox(height: 16),
                  if (c.error != null) ...[ErrorNote(message: c.error!, onRetry: c.load), const SizedBox(height: 16)],
                ];

                if (data == null) {
                  return ListView(
                    padding: EdgeInsets.fromLTRB(pad, 16, pad, 32),
                    children: [
                      MaxWidth(child: Column(children: top)),
                      if (c.loading)
                        const Padding(
                          padding: EdgeInsets.all(48),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                    ],
                  );
                }

                final hero = _HeroCard(data: data);
                final sync = _SyncCard(controller: c, onSync: _sync);
                final empty = data.transactionCount == 0;

                final primary = <Widget>[
                  hero,
                  const SizedBox(height: 16),
                  sync,
                  if (!empty && data.spendByCategory.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _WhereItWent(data: data, onTap: _openCategory),
                  ],
                  if (!empty) ...[
                    const SizedBox(height: 24),
                    _DailySpend(data: data, isCurrentMonth: c.isCurrentMonth),
                  ],
                ];

                final secondary = <Widget>[
                  if (empty)
                    _EmptyMonth(hasSynced: c.hasSynced)
                  else ...[
                    SectionHeader('Recent', action: 'See all', onAction: widget.onOpenTransactions),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: Column(children: [for (final t in data.recent) TransactionRow(t, onTap: () => _edit(t))]),
                    ),
                  ],
                  if (data.topMerchants.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _TopMerchants(merchants: data.topMerchants),
                  ],
                  if (c.trend.isNotEmpty) ...[const SizedBox(height: 24), _Trend(trend: c.trend)],
                ];

                return ListView(
                  padding: EdgeInsets.fromLTRB(pad, 16, pad, 32),
                  children: [
                    MaxWidth(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...top,
                          if (wide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: primary),
                                ),
                                const SizedBox(width: 24),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: secondary),
                                ),
                              ],
                            )
                          else ...[
                            ...primary,
                            const SizedBox(height: 24),
                            ...secondary,
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.syncing, required this.onSync});
  final bool syncing;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    return Row(
      children: [
        if (user != null) ProfileAvatar(user, radius: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greeting(), style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              Text(
                user?.fullName ?? 'Welcome',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        SquareIconButton(
          icon: Icons.sync_rounded,
          tooltip: 'Sync SMS',
          onPressed: syncing ? null : onSync,
          child:
              syncing ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : null,
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.data});
  final MonthlyDashboard data;

  @override
  Widget build(BuildContext context) {
    final change = data.spendChange;
    const label = TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xCCFFFFFF));
    const value = TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.deep.withValues(alpha: 0.30),
            blurRadius: 24,
            spreadRadius: -6,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Spent in ${monthName(data.year, data.month)}', style: label)),
              if (change != null) _ChangePill(change),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              money(data.totalSpent),
              style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ),
          Text('${data.transactionCount} payment${data.transactionCount == 1 ? '' : 's'}', style: label),
          const SizedBox(height: 16),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.15)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Received', style: label),
                    const SizedBox(height: 2),
                    Text('+${money(data.totalReceived)}', style: value.copyWith(color: AppColors.mint)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Net', style: label),
                    const SizedBox(height: 2),
                    Text('${data.net < 0 ? '−' : '+'}${money(data.net.abs())}', style: value),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChangePill extends StatelessWidget {
  const _ChangePill(this.change);
  final double change;

  @override
  Widget build(BuildContext context) {
    final up = change > 0;
    final pct = (change.abs() * 100).round();
    return Semantics(
      label: '$pct percent ${up ? 'more' : 'less'} than last month',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
              size: 14,
              color: up ? AppColors.gold : AppColors.mint,
            ),
            const SizedBox(width: 4),
            Text(
              '$pct% vs last month',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

/// Live-sync status, the first-sync prompt, or progress while reading the inbox.
class _SyncCard extends StatelessWidget {
  const _SyncCard({required this.controller, required this.onSync});
  final DashboardController controller;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c.syncing && c.syncStatus != null) {
      return InfoNote(
        icon: Icons.sync_rounded,
        text: c.syncStatus!,
        trailing: const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (!c.hasSynced) {
      return AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                IconBadge(Icons.sms_outlined, size: 44),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Add your payments from SMS',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'We read bank and UPI messages once, save them, and then add each new one as it arrives.',
              style: TextStyle(fontSize: 13, height: 1.45, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            PrimaryButton(label: 'Read my bank SMS', busy: c.syncing, onPressed: onSync),
          ],
        ),
      );
    }
    final last = c.lastSyncedAt;
    return InfoNote(
      icon: Icons.bolt_rounded,
      text: 'Live sync is on: new bank SMS are added as they arrive.'
          '${last == null ? '' : ' Last checked ${timeAgo(last)}.'}',
      trailing: TextButton(
        onPressed: c.syncing ? null : onSync,
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 32),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        child: const Text('Sync now'),
      ),
    );
  }
}

class _WhereItWent extends StatelessWidget {
  const _WhereItWent({required this.data, required this.onTap});
  final MonthlyDashboard data;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final cats = data.spendByCategory.take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Where it went'),
        AppCard(
          child: Row(
            children: [
              DonutChart(
                slices: [for (final c in data.spendByCategory) DonutSlice(c.amount, categoryStyle(c.category).color)],
                size: 120,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      moneyCompact(data.totalSpent),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const Text('spent', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    for (final c in cats)
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => onTap(c.category),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              ChartLegend('', categoryStyle(c.category).color, round: true),
                              Expanded(
                                child: Text(
                                  c.category,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Text(
                                '${c.percent.round()}%',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DailySpend extends StatelessWidget {
  const _DailySpend({required this.data, required this.isCurrentMonth});
  final MonthlyDashboard data;
  final bool isCurrentMonth;

  @override
  Widget build(BuildContext context) {
    final days = DateTime(data.year, data.month + 1, 0).day;
    final values = List<double>.filled(days, 0);
    for (final d in data.daily) {
      if (d.date.year == data.year && d.date.month == data.month) values[d.date.day - 1] += d.spent;
    }
    final avg = data.totalSpent / (isCurrentMonth ? DateTime.now().day : days);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Daily spend'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: money(avg),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                    const TextSpan(text: '  a day on average'),
                  ],
                ),
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              DailyBars(values: values, highlight: isCurrentMonth ? DateTime.now().day - 1 : null),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final d in ['1', '${(days / 2).ceil()}', '$days'])
                    Text(d, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TopMerchants extends StatelessWidget {
  const _TopMerchants({required this.merchants});
  final List<MerchantTotal> merchants;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader('Top merchants'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (final m in merchants.take(5))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        CategoryTile(m.category, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.merchant,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${m.count} payment${m.count == 1 ? '' : 's'}',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Text(money(m.amount), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
}

class _Trend extends StatelessWidget {
  const _Trend({required this.trend});
  final List<MonthlyTrend> trend;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader('Last 6 months'),
          AppCard(
            child: Column(
              children: [
                TrendBars(months: [for (final m in trend) (shortMonth(m.year, m.month), m.spent, m.received)]),
                const SizedBox(height: 12),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ChartLegend('Spent', AppColors.primary),
                    SizedBox(width: 16),
                    ChartLegend('Received', AppColors.mint),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
}

class _EmptyMonth extends StatelessWidget {
  const _EmptyMonth({required this.hasSynced});
  final bool hasSynced;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        child: Column(
          children: [
            const IconBadge(Icons.receipt_long_outlined),
            const SizedBox(height: 14),
            const Text('No payments this month', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              hasSynced
                  ? 'New bank SMS will show up here as soon as they arrive.'
                  : 'Read your bank SMS to fill in your spending.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
}
