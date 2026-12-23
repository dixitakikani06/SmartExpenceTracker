import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../ui/app_colors.dart';
import '../../ui/responsive.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/category_tile.dart';
import '../../ui/widgets/surfaces.dart';
import '../../ui/widgets/transaction_row.dart';
import '../dashboard/dashboard_controller.dart';
import 'transaction_editor.dart';

enum _Kind { all, spent, received }

/// Searchable, paged list of one month's payments, grouped by day
/// (Figma "06 · Transactions"). Optionally limited to one category.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, this.month, this.category, this.standalone = false});

  final DateTime? month;
  final String? category;

  /// True when pushed on top of another page (shows a back button).
  final bool standalone;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _items = <TransactionModel>[];
  final _scroll = ScrollController();
  final _searchField = TextEditingController();
  Timer? _debounce;

  late DateTime _month;
  String? _category;
  _Kind _kind = _Kind.all;
  String _search = '';
  int _page = 0;
  int _total = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  /// Bumped on every reload so answers to an older request are dropped.
  int _generation = 0;
  int? _seenRevision;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = widget.month ?? DateTime(now.year, now.month);
    _category = widget.category;
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
    });
    _reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _searchField.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    _generation++;
    _items.clear();
    _page = 0;
    _total = 0;
    _hasMore = true;
    _loading = false;
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await context.read<ApiClient>().transactions(
            from: _month,
            to: DateTime(_month.year, _month.month + 1, 0),
            category: _category,
            type: switch (_kind) {
              _Kind.all => null,
              _Kind.spent => 'Debit',
              _Kind.received => 'Credit',
            },
            search: _search,
            page: _page + 1,
          );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(result.items);
        _page = result.page;
        _total = result.totalCount;
        _hasMore = result.hasMore;
      });
    } on ApiException catch (e) {
      if (mounted && generation == _generation) setState(() => _error = e.message);
    } finally {
      if (mounted && generation == _generation) setState(() => _loading = false);
    }
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (value.trim() == _search) return;
      _search = value.trim();
      _reload();
    });
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _reload();
  }

  void _setKind(_Kind kind) {
    if (kind == _kind) return;
    setState(() => _kind = kind);
    _reload();
  }

  void _setCategory(String? category) {
    setState(() => _category = category);
    _reload();
  }

  Future<void> _pickCategory() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _CategoryPicker(selected: _category),
    );
    if (picked != null) _setCategory(picked.isEmpty ? null : picked);
  }

  Future<void> _edit(TransactionModel txn) async {
    if (!await showTransactionEditor(context, txn)) return;
    // The dashboard reloads too, which bumps the revision and reloads this list.
    if (mounted) await context.read<DashboardController>().load();
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  @override
  Widget build(BuildContext context) {
    // A new SMS or an edit elsewhere changed the data: show it.
    final revision = context.select<DashboardController, int>((c) => c.revision);
    if (_seenRevision != null && _seenRevision != revision) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reload();
      });
    }
    _seenRevision = revision;

    final width = MediaQuery.sizeOf(context).width;
    final pad = Breakpoints.horizontalPadding(width);

    // Group the loaded payments by day, keeping the server's newest-first order.
    final groups = <(String, List<TransactionModel>)>[];
    for (final t in _items) {
      final label = dayLabel(t.occurredAt);
      if (groups.isEmpty || groups.last.$1 != label) groups.add((label, []));
      groups.last.$2.add(t);
    }

    return Scaffold(
      body: DecoratedPage(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _reload,
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(pad, 16, pad, 0),
                  sliver: SliverToBoxAdapter(
                    child: MaxWidth(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              if (widget.standalone) ...[const AppBackButton(), const SizedBox(width: 12)],
                              Expanded(
                                child: Text(
                                  widget.standalone && widget.category != null ? widget.category! : 'Transactions',
                                  style: Theme.of(context).textTheme.headlineSmall,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _searchField,
                            onChanged: _onSearch,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Search name, UPI ID or note',
                              prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textSecondary),
                              suffixIcon: ListenableBuilder(
                                listenable: _searchField,
                                builder: (context, _) => _searchField.text.isEmpty
                                    ? const SizedBox.shrink()
                                    : IconButton(
                                        tooltip: 'Clear',
                                        icon: const Icon(Icons.close_rounded),
                                        onPressed: () {
                                          _searchField.clear();
                                          _onSearch('');
                                        },
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          MonthSwitcher(
                            month: _month,
                            onPrevious: () => _shiftMonth(-1),
                            onNext: _isCurrentMonth ? null : () => _shiftMonth(1),
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final (kind, label) in const [
                                  (_Kind.all, 'All'),
                                  (_Kind.spent, 'Spent'),
                                  (_Kind.received, 'Received'),
                                ]) ...[
                                  _FilterPill(label: label, selected: _kind == kind, onTap: () => _setKind(kind)),
                                  const SizedBox(width: 8),
                                ],
                                _FilterPill(
                                  label: _category ?? 'Category',
                                  icon: _category == null ? Icons.tune_rounded : Icons.close_rounded,
                                  selected: _category != null,
                                  onTap: _category == null ? _pickCategory : () => _setCategory(null),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (_error != null) ...[
                            ErrorNote(message: _error!, onRetry: _reload),
                            const SizedBox(height: 12),
                          ],
                          if (_items.isNotEmpty)
                            Text(
                              '$_total payment${_total == 1 ? '' : 's'}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_items.isEmpty && !_loading && _error == null)
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: pad, vertical: 24),
                    sliver: SliverToBoxAdapter(
                      child: MaxWidth(child: _Empty(searching: _search.isNotEmpty)),
                    ),
                  ),
                for (final (label, txns) in groups)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(pad, 16, pad, 0),
                    sliver: SliverToBoxAdapter(
                      child: MaxWidth(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: 4, bottom: 8),
                              child: Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            AppCard(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              child: Column(
                                children: [
                                  for (final t in txns) TransactionRow(t, showDate: false, onTap: () => _edit(t)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
                    child: _loading ? const Center(child: CircularProgressIndicator()) : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? AppColors.primary : AppColors.card,
          shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.primary : AppColors.border)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    if (icon != null) ...[
                      const SizedBox(width: 6),
                      Icon(icon, size: 16, color: selected ? Colors.white : AppColors.textSecondary),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Bottom sheet listing the categories. Pops the chosen one, or '' for all.
class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({required this.selected});
  final String? selected;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text('Show one category', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              ListTile(
                leading: const Icon(Icons.all_inclusive_rounded),
                title: const Text('All categories'),
                selected: selected == null,
                onTap: () => Navigator.pop(context, ''),
              ),
              for (final c in knownCategories)
                ListTile(
                  leading: CategoryTile(c, size: 36),
                  title: Text(c),
                  selected: selected == c,
                  trailing: selected == c ? const Icon(Icons.check_rounded) : null,
                  onTap: () => Navigator.pop(context, c),
                ),
            ],
          ),
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.searching});
  final bool searching;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        child: Column(
          children: [
            IconBadge(searching ? Icons.search_off_rounded : Icons.receipt_long_outlined),
            const SizedBox(height: 14),
            Text(
              searching ? 'Nothing matches your search' : 'No payments here',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Try another month or filter.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
}
