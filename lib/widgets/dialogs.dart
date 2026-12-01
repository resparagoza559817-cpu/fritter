import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../utils/format.dart';

// ---------------------------------------------------------------- text prompt

/// Asks for one line of text. Returns null if cancelled.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
  String confirmLabel = 'Save',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextPromptDialog(
      title: title,
      label: label,
      initial: initial,
      confirmLabel: confirmLabel,
    ),
  );
}

class _TextPromptDialog extends StatefulWidget {
  final String title;
  final String label;
  final String initial;
  final String confirmLabel;

  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.confirmLabel,
  });

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(labelText: widget.label),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

// -------------------------------------------------------------------- confirm

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

// --------------------------------------------------------------------- budget

/// What the dialog returns: an amount in cents per period, or null for
/// "no budget for that period".
class _BudgetChoice {
  final Map<String, int?> amounts;

  const _BudgetChoice(this.amounts);
}

/// Opens the budget dialog and saves what the user picked.
Future<void> showBudgetDialog(BuildContext context) async {
  final state = context.read<AppState>();
  final result = await showDialog<_BudgetChoice>(
    context: context,
    builder: (_) => _BudgetDialog(existing: state.budgetAmounts),
  );
  if (result == null) return;
  await state.saveBudgets(result.amounts);
}

class _BudgetDialog extends StatefulWidget {
  final Map<String, int> existing;

  const _BudgetDialog({required this.existing});

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  static const _periods = ['daily', 'weekly', 'monthly'];
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String?> _errors = {};

  @override
  void initState() {
    super.initState();
    for (final p in _periods) {
      final cents = widget.existing[p];
      _controllers[p] = TextEditingController(
        text: cents == null ? '' : (cents / 100).toStringAsFixed(2),
      );
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final result = <String, int?>{};
    final errors = <String, String?>{};
    for (final p in _periods) {
      final text = _controllers[p]!.text.trim().replaceAll(',', '');
      if (text.isEmpty) {
        result[p] = null; // no budget for this period
        continue;
      }
      final value = double.tryParse(text);
      if (value == null || value <= 0) {
        errors[p] = 'Enter an amount above 0, or leave it empty';
      } else {
        result[p] = (value * 100).round();
      }
    }
    if (errors.isNotEmpty) {
      setState(() {
        _errors
          ..clear()
          ..addAll(errors);
      });
      return;
    }
    Navigator.of(context).pop(_BudgetChoice(result));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Budgets'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Fill in any of them. Leave a box empty for no limit.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            for (final p in _periods) ...[
              TextField(
                controller: _controllers[p],
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  labelText: '${periodName(p)} budget (PHP)',
                  prefixText: '₱ ',
                  errorText: _errors[p],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

// ------------------------------------------------------- "are you sure?" check

/// Catches typos before saving: a very large amount, or a date in the future.
/// Returns true if it is fine to go ahead.
Future<bool> confirmOddEntry(
  BuildContext context, {
  required int cents,
  required String currency,
  required double usdRate,
  DateTime? date, // null for things where a future date is normal
}) async {
  final php = currency == 'USD' ? (cents * usdRate).round() : cents;
  if (php > 5000000) {
    final about = currency == 'USD' ? ' (about ${pesos(php)})' : '';
    final ok = await confirmDialog(
      context,
      title: 'That is a big amount',
      message: 'You entered ${moneyIn(currency, cents)}$about. Is that right?',
      confirmLabel: 'Yes, save',
    );
    if (!ok) return false;
    if (!context.mounted) return false;
  }
  if (date != null && dateOnly(date).isAfter(dateOnly(DateTime.now()))) {
    final ok = await confirmDialog(
      context,
      title: 'Date is in the future',
      message:
          'This is dated ${formatDate(date)}, which has not happened yet. Save it anyway?',
      confirmLabel: 'Save anyway',
    );
    if (!ok) return false;
  }
  return true;
}
