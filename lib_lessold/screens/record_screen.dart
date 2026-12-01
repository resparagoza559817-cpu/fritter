import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

/// The Record tab. It is also used (with [editing]) to edit an expense.
class RecordScreen extends StatefulWidget {
  final Expense? editing;
  final VoidCallback? onFirstEntry;

  const RecordScreen({super.key, this.editing, this.onFirstEntry});

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  int? _categoryId;
  String _currency = 'PHP';
  String _frequency = 'monthly';
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _categoryId = e.categoryId;
      _currency = e.currency;
      _date = e.date;
      _nameCtrl.text = e.name;
      _descCtrl.text = e.description;
      _amountCtrl.text = (e.amountCents / 100).toStringAsFixed(2);
    }
    // Redraw while typing so the peso preview stays up to date.
    _amountCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- helpers

  int? _parseCents(String text) {
    final value = double.tryParse(text.trim().replaceAll(',', ''));
    if (value == null || value <= 0) return null;
    return (value * 100).round();
  }

  /// The chosen category, or General if nothing valid is chosen.
  int _selectedId(AppState state) {
    final id = _categoryId;
    if (id != null && state.categoryById(id) != null) return id;
    return state.generalCategory.id;
  }

  bool _isSubscriptionMode(AppState state) {
    if (widget.editing != null) return false;
    final c = state.categoryById(_selectedId(state));
    return c != null && c.isPreset && c.name == 'Subscriptions';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final now = DateTime.now();
    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day, now.hour, now.minute);
    });
  }

  Future<void> _addCategory() async {
    final state = context.read<AppState>();
    final name = await promptText(
      context,
      title: 'New category',
      label: 'Category name',
      confirmLabel: 'Add',
    );
    if (name == null) return;
    final id = await state.addCategory(name);
    if (!mounted) return;
    if (id != null) setState(() => _categoryId = id);
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _nameCtrl.clear();
    _descCtrl.clear();
    _amountCtrl.clear();
    setState(() {
      _categoryId = null;
      _currency = 'PHP';
      _frequency = 'monthly';
      _date = DateTime.now();
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final state = context.read<AppState>();
    final cents = _parseCents(_amountCtrl.text);
    if (cents == null) return;

    final categoryId = _selectedId(state);
    final isSubscription = _isSubscriptionMode(state);
    final wasEmpty = state.expenses.isEmpty && state.subscriptions.isEmpty;
    final editing = widget.editing;

    // Catch typos (huge amount, future date) before saving.
    final fine = await confirmOddEntry(
      context,
      cents: cents,
      currency: _currency,
      usdRate: state.usdRate,
      date: isSubscription ? null : _date,
    );
    if (!fine || !mounted) return;

    if (editing != null) {
      await state.updateExpense(
        editing,
        categoryId: categoryId,
        name: _nameCtrl.text,
        description: _descCtrl.text,
        amountCents: cents,
        currency: _currency,
        date: _date,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      return;
    }

    if (isSubscription) {
      await state.addSubscription(
        name: _nameCtrl.text,
        description: _descCtrl.text,
        amountCents: cents,
        currency: _currency,
        frequency: _frequency,
        nextDue: _date,
      );
    } else {
      await state.addExpense(
        categoryId: categoryId,
        name: _nameCtrl.text,
        description: _descCtrl.text,
        amountCents: cents,
        currency: _currency,
        date: _date,
      );
    }
    if (!mounted) return;

    _resetForm();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isSubscription ? 'Subscription added.' : 'Expense saved.'),
      ),
    );
    if (wasEmpty) widget.onFirstEntry?.call();
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (state.categories.isEmpty) return const SizedBox.shrink();

    final editing = widget.editing != null;
    final selectedId = _selectedId(state);
    final isSubscription = _isSubscriptionMode(state);
    const gap = SizedBox(height: 16);

    // Peso preview for USD entries.
    final cents = _parseCents(_amountCtrl.text);
    final preview = (_currency == 'USD' && cents != null)
        ? ' (about ${pesos((cents * state.usdRate).round())})'
        : '';

    final form = Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Hint(
            editing
                ? 'Change anything you like, then tap Save changes.'
                : 'Pick a category, give it a name, enter the amount, then save. Not sure which category? Use General.',
          ),
          // 1. Category is always asked first.
          Row(
            children: [
              Expanded(
                child: InputDecorator(
                  decoration: fieldDecoration('Category'),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: selectedId,
                      isExpanded: true,
                      items: state.categories
                          .map((c) => DropdownMenuItem(
                                value: c.id,
                                child: Text(c.name),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _categoryId = v);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: _addCategory,
                icon: const Icon(Icons.add),
                tooltip: 'New category',
              ),
            ],
          ),
          gap,

          // 2. Subscription-only fields.
          if (isSubscription) ...[
            const Hint(
              'This creates a subscription, not an expense. It only becomes an expense when you tap Mark as paid in Subscriptions.',
            ),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'weekly', label: Text('Weekly')),
                ButtonSegment(value: 'monthly', label: Text('Monthly')),
              ],
              selected: {_frequency},
              onSelectionChanged: (s) => setState(() => _frequency = s.first),
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: sage,
                selectedForegroundColor: forest,
              ),
            ),
            gap,
          ],

          // 3. Fields every entry has.
          TextFormField(
            controller: _nameCtrl,
            decoration: fieldDecoration(isSubscription ? 'Subscription name' : 'Expense name'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Give it a name' : null,
          ),
          gap,
          TextFormField(
            controller: _descCtrl,
            decoration: fieldDecoration('Description (optional)'),
            maxLines: 2,
          ),
          gap,
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'PHP', label: Text('₱ PHP')),
              ButtonSegment(value: 'USD', label: Text('\$ USD')),
            ],
            selected: {_currency},
            onSelectionChanged: (s) => setState(() => _currency = s.first),
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: sage,
              selectedForegroundColor: forest,
            ),
          ),
          gap,
          TextFormField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            decoration: fieldDecoration(
              'Amount of money',
              prefix: _currency == 'PHP' ? '₱ ' : '\$ ',
            ),
            validator: (v) =>
                _parseCents(v ?? '') == null ? 'Enter an amount above 0' : null,
          ),
          if (_currency == 'USD')
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                '1 USD = ₱${state.usdRate.toStringAsFixed(2)}$preview',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          gap,
          InkWell(
            onTap: _pickDate,
            child: InputDecorator(
              decoration: fieldDecoration(
                isSubscription ? 'Next due date' : 'Date',
              ),
              child: Text(formatDate(_date)),
            ),
          ),
          Hint(
            isSubscription
                ? 'The date the next payment is due. Fritter reminds you before it.'
                : 'Tap the date to change it, for example if you are logging yesterday\'s purchase.',
            padding: const EdgeInsets.only(top: 6, left: 4),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _save,
            style: FilledButton.styleFrom(
              backgroundColor: forest,
              foregroundColor: cream,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: Text(
              editing
                  ? 'Save changes'
                  : (isSubscription ? 'Add subscription' : 'Save entry'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (!editing) return form;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit expense'),
        backgroundColor: forest,
        foregroundColor: cream,
      ),
      body: form,
    );
  }
}
