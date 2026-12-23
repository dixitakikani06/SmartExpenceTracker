import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../ui/app_colors.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/category_tile.dart';
import '../../ui/widgets/surfaces.dart';

/// Bottom sheet with a payment's details (Figma "07 · Detail"). The user can
/// give it a name, change its category and add a note; all are saved to the
/// server. Returns true when something was saved.
Future<bool> showTransactionEditor(BuildContext context, TransactionModel txn) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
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
  final _form = GlobalKey<FormState>();
  late String _category = knownCategories.contains(widget.txn.category) ? widget.txn.category : 'Other';
  late final _name = TextEditingController(text: widget.txn.merchant ?? '');
  late final _note = TextEditingController(text: widget.txn.note ?? '');
  bool _applyToMerchant = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  String? get _changedName {
    final name = _name.text.trim();
    return name.isNotEmpty && name != (widget.txn.merchant ?? '') ? name : null;
  }

  String? get _changedNote {
    final note = _note.text.trim();
    return note != (widget.txn.note ?? '') ? note : null;
  }

  String? get _changedCategory => _category != widget.txn.category ? _category : null;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final name = _changedName;
    final note = _changedNote;
    final category = _changedCategory;
    final navigator = Navigator.of(context);
    if (name == null && note == null && category == null) {
      navigator.pop(false);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final (_, others) = await context.read<ApiClient>().updateTransaction(
            widget.txn.id,
            merchant: name,
            category: category,
            note: note,
            applyToMerchant: _applyToMerchant,
          );
      navigator.pop(true);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            others > 0
                ? 'Saved. Also updated $others other payment${others == 1 ? '' : 's'} to the same ${widget.txn.counterpartyVpa != null ? 'UPI ID' : 'merchant'}.'
                : 'Saved.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.txn;
    final credit = !t.isDebit;
    final matchBy = t.counterpartyVpa != null ? 'UPI ID' : 'merchant';

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Amount, big and centred, like the Figma detail page.
                  Center(child: CategoryTile(_category, size: 56)),
                  const SizedBox(height: 12),
                  Text(
                    '${credit ? '+' : '−'}${moneyExact(t.amount)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: credit ? AppColors.moneyIn : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${credit ? 'Received' : 'Paid'} · ${dayTime(t.occurredAt)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      DetailChip(t.channel, icon: Icons.swap_horiz_rounded),
                      if (t.bank != null) DetailChip(t.bank!, icon: Icons.account_balance_outlined),
                      if (t.accountLast4 != null)
                        DetailChip('A/c ••${t.accountLast4}', icon: Icons.credit_card_rounded),
                      if (t.counterpartyVpa != null)
                        DetailChip(t.counterpartyVpa!, icon: Icons.alternate_email_rounded),
                      if (t.referenceNumber != null) DetailChip('Ref ${t.referenceNumber}', icon: Icons.tag_rounded),
                      if (t.availableBalance != null)
                        DetailChip('Bal ${money(t.availableBalance!)}', icon: Icons.savings_outlined),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (t.needsName) ...[
                    const InfoNote(
                      icon: Icons.edit_note_rounded,
                      text: 'The SMS did not say who this was. Give it a name so it is easy to find.',
                    ),
                    const SizedBox(height: 16),
                  ],
                  FieldLabel(credit ? 'Received from' : 'Paid to'),
                  TextFormField(
                    key: const Key('txn-name'),
                    controller: _name,
                    enabled: !_saving,
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      hintText: t.counterpartyVpa ?? 'e.g. Ramesh, Rent, Swiggy',
                      counterText: '',
                      prefixIcon: const Icon(Icons.storefront_outlined, color: AppColors.primary),
                    ),
                    validator: (v) => (v?.trim().isEmpty ?? true) && !t.needsName ? 'A name cannot be blank' : null,
                  ),
                  const SizedBox(height: 20),
                  const FieldLabel('Category'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in knownCategories)
                        _CategoryChoice(
                          c,
                          selected: c == _category,
                          onTap: () {
                            if (!_saving) setState(() => _category = c);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _applyToMerchant,
                      onChanged: _saving ? null : (v) => setState(() => _applyToMerchant = v),
                      title: Text(
                        'Use for every payment to this $matchBy',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Past ones change now; new SMS get this name and category automatically.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const FieldLabel('Note'),
                  TextField(
                    controller: _note,
                    enabled: !_saving,
                    maxLength: 500,
                    minLines: 1,
                    maxLines: 3,
                    decoration: const InputDecoration(hintText: 'Add a note (optional)'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
                  ],
                  const SizedBox(height: 16),
                  PrimaryButton(label: 'Save', busy: _saving, onPressed: _save, showArrow: false),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryChoice extends StatelessWidget {
  const _CategoryChoice(this.category, {required this.selected, required this.onTap});
  final String category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = categoryStyle(category);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? s.background : AppColors.card,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? s.color : AppColors.border, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(s.icon, size: 16, color: s.color),
                const SizedBox(width: 6),
                Text(
                  category,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? s.color : AppColors.textPrimary,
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
