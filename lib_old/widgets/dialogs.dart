import 'package:flutter/material.dart';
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

class _BudgetChoice {
  final int? cents;
  final String? period;
  final bool remove;

  const _BudgetChoice({this.cents, this.period, this.remove = false});
}

/// Opens the budget dialog and saves what the user picked.
Future<void> showBudgetDialog(BuildContext context) async {
  final state = context.read<AppState>();
  final result = await showDialog<_BudgetChoice>(
    context: context,
    builder: (_) => _BudgetDialog(existing: state.budget),
  );
  if (result == null) return;
  if (result.remove) {
    await state.clearBudget();
  } else if (result.cents != null && result.period != null) {
    await state.setBudget(result.cents!, result.period!);
  }
}

class _BudgetDialog extends StatefulWidget {
  final Budget? existing;

  const _BudgetDialog({required this.existing});

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  late final TextEditingController _controller;
  late String _period;
  String? _error;

  @override
  void initState() {
    super.initState();
    final b = widget.existing;
    _controller = TextEditingController(
      text: b == null ? '' : (b.amountCents / 100).toStringAsFixed(2),
    );
    _period = b?.period ?? 'monthly';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = double.tryParse(_controller.text.trim().replaceAll(',', ''));
    if (value == null || value <= 0) {
      setState(() => _error = 'Enter an amount above 0');
      return;
    }
    Navigator.of(context)
        .pop(_BudgetChoice(cents: (value * 100).round(), period: _period));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Budget'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount in PHP',
              prefixText: '₱ ',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 16),
          DropdownButton<String>(
            value: _period,
            isExpanded: true,
            items: ['daily', 'weekly', 'monthly']
                .map((p) => DropdownMenuItem(value: p, child: Text(periodName(p))))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _period = v);
            },
          ),
        ],
      ),
      actions: [
        if (widget.existing != null)
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(const _BudgetChoice(remove: true)),
            child: const Text('Remove'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
