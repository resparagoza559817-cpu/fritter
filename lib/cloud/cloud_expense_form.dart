import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'cloud_expense.dart';
import 'cloud_expense_repository.dart';

/// CREATE + UPDATE screen. If [editing] is given the form is pre-filled and
/// saving updates that record; otherwise saving creates a new one.
class CloudExpenseForm extends StatefulWidget {
  final CloudExpense? editing;
  const CloudExpenseForm({super.key, this.editing});

  @override
  State<CloudExpenseForm> createState() => _CloudExpenseFormState();
}

class _CloudExpenseFormState extends State<CloudExpenseForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late String _category;
  late DateTime _date;
  bool _saving = false;

  bool get _isEdit => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _name = TextEditingController(text: e?.name ?? '');
    _amount = TextEditingController(
        text: e == null ? '' : (e.amountCents / 100).toStringAsFixed(2));
    _note = TextEditingController(text: e?.note ?? '');
    _category = e?.category ?? 'General';
    _date = e?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    // Runs every validator. If any returns a message, stop here.
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);

    final record = CloudExpense(
      id: widget.editing?.id,
      name: _name.text.trim(),
      category: _category,
      note: _note.text.trim(),
      amountCents: (double.parse(_amount.text) * 100).round(),
      date: _date,
    );

    try {
      final repo = CloudExpenseRepository();
      if (_isEdit) {
        await repo.update(record);
      } else {
        await repo.create(record);
      }
      navigator.pop();
      messenger.showSnackBar(SnackBar(
        content: Text(_isEdit ? 'Record updated.' : 'Record saved.'),
        persist: false,
      ));
    } on CloudException catch (err) {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(
          SnackBar(content: Text(err.message), persist: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Category choices come from the profile's own categories.
    final names = context.read<AppState>().categories.map((c) => c.name).toList();
    if (!names.contains(_category)) names.add(_category);

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit record' : 'New record')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Hint('Fill in the fields and tap Save. The record is stored in Cloud Firestore.'),
            TextFormField(
              controller: _name,
              decoration: fieldDecoration('Name'),
              maxLength: 40,
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return 'Give it a name';
                if (t.length < 2) return 'The name is too short';
                return null;
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _amount,
              decoration: fieldDecoration('Amount', prefix: '₱'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                if (n == null) return 'Enter an amount';
                if (n <= 0) return 'Enter an amount above 0';
                if (n > 10000000) return 'That amount is too large';
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: fieldDecoration('Category'),
              items: [
                for (final n in names) DropdownMenuItem(value: n, child: Text(n)),
              ],
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today),
              label: Text(formatDate(_date)),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              decoration: fieldDecoration('Note (optional)'),
              maxLength: 100,
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : (_isEdit ? 'Save changes' : 'Save record')),
            ),
          ],
        ),
      ),
    );
  }
}
