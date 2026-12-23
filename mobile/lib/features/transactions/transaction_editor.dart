import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../widgets/transaction_tile.dart';

/// Bottom sheet showing a transaction's details and letting the user change its
/// category. Returns true when something was saved.
Future<bool> showTransactionEditor(BuildContext context, TransactionModel txn) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _TransactionEditor(txn: txn),
  );
  return saved ?? false;
}

class _TransactionEditor extends StatefulWidget {
  const _TransactionEditor({required this.txn});
  final TransactionModel txn;

  @override
  State<_TransactionEditor> createState() => _TransactionEditorState();
}

class _TransactionEditorState extends State<_TransactionEditor> {
  late String _category = widget.txn.category;
  late final _note = TextEditingController(text: widget.txn.note ?? '');
  bool _applyToMerchant = true;
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final api = context.read<ApiClient>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final categoryChanged = _category != widget.txn.category;
      final (_, others) = await api.updateTransaction(
        widget.txn.id,
        category: categoryChanged ? _category : null,
        note: _note.text.trim() != (widget.txn.note ?? '') ? _note.text.trim() : null,
        applyToMerchant: _applyToMerchant,
      );
      navigator.pop(true);
      if (categoryChanged && others > 0) {
        messenger.showSnackBar(SnackBar(content: Text('Also moved $others other payment${others == 1 ? '' : 's'} to $_category.')));
      }
    } on ApiException catch (e) {
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.txn;
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CategoryAvatar(_category, radius: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.displayName, style: theme.textTheme.titleMedium),
                      Text(dayTime(t.occurredAt), style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                Text(
                  '${t.isDebit ? '−' : '+'}${moneyExact(t.amount)}',
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (t.bank != null) Chip(label: Text(t.bank!)),
                if (t.accountLast4 != null) Chip(label: Text('A/c ••${t.accountLast4}')),
                Chip(label: Text(t.channel)),
                if (t.counterpartyVpa != null) Chip(label: Text(t.counterpartyVpa!)),
                if (t.referenceNumber != null) Chip(label: Text('Ref ${t.referenceNumber}')),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: knownCategories.contains(_category) ? _category : 'Other',
              decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
              items: [
                for (final c in knownCategories)
                  DropdownMenuItem(
                    value: c,
                    child: Row(children: [Icon(categoryStyle(c).icon, size: 18), const SizedBox(width: 8), Text(c)]),
                  ),
              ],
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _applyToMerchant,
              onChanged: (v) => setState(() => _applyToMerchant = v),
              title: const Text('Always use this for this merchant'),
              subtitle: const Text('Also updates its past and future payments'),
            ),
            TextField(
              controller: _note,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Note', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
