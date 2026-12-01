import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

/// Manage subscriptions. Fritter never logs a payment by itself: the user
/// taps "Mark as paid" (creates an expense) or "Skip".
class SubscriptionsScreen extends StatelessWidget {
  const SubscriptionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Subscriptions'),
        backgroundColor: forest,
        foregroundColor: cream,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const SubscriptionFormScreen()),
        ),
        backgroundColor: forest,
        foregroundColor: cream,
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: s.subscriptions.isEmpty
          ? const EmptyHint('No subscriptions yet.\nTap Add to create one.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              children: [
                const Hint(
                  'Mark as paid: you paid it, so it is logged as an expense. '
                  'Skip: you did not pay this time, nothing is logged. '
                  'Pause (⋮ menu): stop tracking it for now. '
                  'Fritter never logs a payment on its own.',
                ),
                for (final sub in s.subscriptions) _SubscriptionCard(sub),
              ],
            ),
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  final Subscription sub;

  const _SubscriptionCard(this.sub);

  void _onAction(BuildContext context, String action) {
    final state = context.read<AppState>();
    if (action == 'edit') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => SubscriptionFormScreen(editing: sub)),
      );
    } else if (action == 'pause') {
      state.togglePause(sub);
    } else if (action == 'delete') {
      final id = sub.id;
      if (id == null) return;
      final messenger = ScaffoldMessenger.of(context);
      state.trashSubscription(id);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Moved "${sub.name}" to Trash.'),
          persist: false,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => state.restoreSubscription(id),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDue = !sub.paused && daysUntil(sub.nextDue) <= 0;
    // Payment buttons only work when the bill is due within 3 days (or late),
    // so the same bill cannot be paid twice in a row.
    final canAct = daysUntil(sub.nextDue) <= 3;

    return Card(
      elevation: 0,
      color: cream,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: isDue ? Colors.red.shade700 : forest, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    sub.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (a) => _onAction(context, a),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(
                      value: 'pause',
                      child: Text(sub.paused ? 'Resume' : 'Pause'),
                    ),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            Text('${moneyIn(sub.currency, sub.amountCents)} · ${sub.frequency}'),
            if (sub.description.isNotEmpty) Text(sub.description),
            const SizedBox(height: 4),
            if (sub.paused)
              const Text('Paused', style: TextStyle(fontWeight: FontWeight.bold))
            else
              Text(
                '${dueText(sub.nextDue)} · ${formatDate(sub.nextDue)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isDue ? Colors.red.shade700 : null,
                ),
              ),
            if (!sub.paused) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  FilledButton.tonal(
                    onPressed: !canAct
                        ? null
                        : () {
                            final state = context.read<AppState>();
                            final messenger = ScaffoldMessenger.of(context);
                            state.markPaid(sub);
                            messenger.showSnackBar(
                              SnackBar(content: Text('Recorded payment for ${sub.name}.')),
                            );
                          },
                    child: const Text('Mark as paid'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: !canAct
                        ? null
                        : () async {
                            final state = context.read<AppState>();
                            final next = nextDueAfter(sub.nextDue, sub.frequency);
                            final ok = await confirmDialog(
                              context,
                              title: 'Skip ${sub.name}?',
                              message:
                                  'Nothing will be logged as an expense. The due date moves to ${formatDate(next)}.',
                              confirmLabel: 'Skip',
                            );
                            if (ok) await state.skipSubscription(sub);
                          },
                    child: const Text('Skip'),
                  ),
                ],
              ),
              if (!canAct)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Available 3 days before the due date.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ the form

class SubscriptionFormScreen extends StatefulWidget {
  final Subscription? editing;

  const SubscriptionFormScreen({super.key, this.editing});

  @override
  State<SubscriptionFormScreen> createState() => _SubscriptionFormScreenState();
}

class _SubscriptionFormScreenState extends State<SubscriptionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  String _currency = 'PHP';
  String _frequency = 'monthly';
  DateTime _nextDue = DateTime.now();

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _nameCtrl.text = e.name;
      _descCtrl.text = e.description;
      _amountCtrl.text = (e.amountCents / 100).toStringAsFixed(2);
      _currency = e.currency;
      _frequency = e.frequency;
      _nextDue = e.nextDue;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  int? _parseCents(String text) {
    final value = double.tryParse(text.trim().replaceAll(',', ''));
    if (value == null || value <= 0) return null;
    return (value * 100).round();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _nextDue,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _nextDue = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final cents = _parseCents(_amountCtrl.text);
    if (cents == null) return;
    final state = context.read<AppState>();
    final editing = widget.editing;

    final fine = await confirmOddEntry(
      context,
      cents: cents,
      currency: _currency,
      usdRate: state.usdRate,
    );
    if (!fine || !mounted) return;

    if (editing == null) {
      await state.addSubscription(
        name: _nameCtrl.text,
        description: _descCtrl.text,
        amountCents: cents,
        currency: _currency,
        frequency: _frequency,
        nextDue: _nextDue,
      );
    } else {
      await state.updateSubscription(
        editing,
        name: _nameCtrl.text,
        description: _descCtrl.text,
        amountCents: cents,
        currency: _currency,
        frequency: _frequency,
        nextDue: _nextDue,
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final editing = widget.editing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit subscription' : 'New subscription'),
        backgroundColor: forest,
        foregroundColor: cream,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Hint(
              'Fritter reminds you before the due date. You tap Mark as paid in the Subscriptions list when you actually pay.',
            ),
            TextFormField(
              controller: _nameCtrl,
              decoration: fieldDecoration('Subscription name'),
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
                'Amount per payment',
                prefix: _currency == 'PHP' ? '₱ ' : '\$ ',
              ),
              validator: (v) =>
                  _parseCents(v ?? '') == null ? 'Enter an amount above 0' : null,
            ),
            gap,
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
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: fieldDecoration('Next due date'),
                child: Text(formatDate(_nextDue)),
              ),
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
                editing ? 'Save changes' : 'Add subscription',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
