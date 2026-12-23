import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../widgets/transaction_tile.dart';
import 'transaction_editor.dart';

/// Paged, searchable list of transactions for one month, optionally one category.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, this.month, this.category, this.standalone = false});

  final DateTime? month;
  final String? category;

  /// True when pushed on top of the dashboard (shows a back button).
  final bool standalone;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _items = <TransactionModel>[];
  final _scroll = ScrollController();
  Timer? _debounce;

  late DateTime _month;
  String? _category;
  String _search = '';
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = widget.month ?? DateTime(now.year, now.month);
    _category = widget.category;
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadMore();
    });
    _reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    _items.clear();
    _page = 0;
    _hasMore = true;
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await context.read<ApiClient>().transactions(
            from: _month,
            to: DateTime(_month.year, _month.month + 1, 0),
            category: _category,
            search: _search,
            page: _page + 1,
          );
      if (!mounted) return;
      setState(() {
        _items.addAll(result.items);
        _page = result.page;
        _hasMore = result.hasMore;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _search = value.trim();
      _reload();
    });
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    if (next.isAfter(DateTime.now())) return;
    setState(() => _month = next);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final total = _items.fold<double>(0, (s, t) => s + (t.isDebit ? t.amount : 0));

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.standalone,
        title: Text(_category ?? 'Transactions'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              onChanged: _onSearch,
              decoration: const InputDecoration(
                hintText: 'Search merchant, UPI ID or note',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(28))),
                isDense: true,
              ),
            ),
          ),
          Row(
            children: [
              IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _shiftMonth(-1)),
              Expanded(child: Text(monthLabel(_month.year, _month.month), textAlign: TextAlign.center)),
              IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _shiftMonth(1)),
            ],
          ),
          if (_category != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  InputChip(
                    label: Text(_category!),
                    onDeleted: () {
                      setState(() => _category = null);
                      _reload();
                    },
                  ),
                  const Spacer(),
                  if (!_hasMore) Text('Spent ${money(total)}', style: Theme.of(context).textTheme.labelLarge),
                ],
              ),
            ),
          if (_error != null)
            ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(_error!),
              trailing: TextButton(onPressed: _reload, child: const Text('Retry')),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _reload,
              child: _items.isEmpty && !_loading
                  ? ListView(children: const [
                      Padding(padding: EdgeInsets.all(48), child: Center(child: Text('No transactions.'))),
                    ])
                  : ListView.separated(
                      controller: _scroll,
                      itemCount: _items.length + (_loading ? 1 : 0),
                      separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                      itemBuilder: (context, i) {
                        if (i >= _items.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        return TransactionTile(_items[i], onTap: () async {
                          if (await showTransactionEditor(context, _items[i])) _reload();
                        });
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
