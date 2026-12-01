import 'package:flutter/material.dart';

import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'cloud_expense.dart';
import 'cloud_expense_form.dart';
import 'cloud_expense_repository.dart';
import 'firebase_setup.dart';

/// READ + DELETE screen: shows the Firestore records live.
class CloudExpensesScreen extends StatelessWidget {
  const CloudExpensesScreen({super.key});

  Future<void> _delete(BuildContext context, CloudExpense e) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete this record?'),
        content: Text('"${e.name}" will be removed from Firestore for good.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await CloudExpenseRepository().delete(e.id!);
      messenger.showSnackBar(
          const SnackBar(content: Text('Record deleted.'), persist: false));
    } on CloudException catch (err) {
      messenger.showSnackBar(
          SnackBar(content: Text(err.message), persist: false));
    }
  }

  void _openForm(BuildContext context, [CloudExpense? editing]) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CloudExpenseForm(editing: editing)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cloud records')),
      floatingActionButton: firebaseReady
          ? FloatingActionButton(
              onPressed: () => _openForm(context),
              tooltip: 'Add record',
              child: const Icon(Icons.add),
            )
          : null,
      body: firebaseReady ? _list(context) : _notReady(),
    );
  }

  Widget _notReady() => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Firebase is not set up yet. Paste your project values into '
            'lib/cloud/firebase_config.dart (see FIREBASE_STEPS.txt) and restart the app.',
            textAlign: TextAlign.center,
          ),
        ),
      );

  Widget _list(BuildContext context) {
    return StreamBuilder<List<CloudExpense>>(
      stream: CloudExpenseRepository().watchAll(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load records. Check your internet and your Firestore rules.\n\n${snap.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snap.data!;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Hint(
              'These records are saved online in Cloud Firestore, separate from your phone data. Tap a record to edit it.',
            ),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: Text('No records yet. Tap + to add one.')),
              ),
            for (final e in items)
              Card(
                elevation: 0,
                color: cream,
                shape: RoundedRectangleBorder(
                  side: const BorderSide(color: forest, width: 2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  title: Text(e.name,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      '${e.category} · ${formatDate(e.date)}${e.note.isEmpty ? '' : '\n${e.note}'}'),
                  isThreeLine: e.note.isNotEmpty,
                  onTap: () => _openForm(context, e),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(pesos(e.amountCents),
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Delete',
                        onPressed: () => _delete(context, e),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
