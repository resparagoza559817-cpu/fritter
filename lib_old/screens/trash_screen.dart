import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// Deleted expenses and subscriptions stay here for 7 days.
class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  String _daysLeft(DateTime deletedAt) {
    final left = 7 - DateTime.now().difference(deletedAt).inDays;
    final days = left < 0 ? 0 : left;
    return 'Removed for good in $days day${days == 1 ? '' : 's'}';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final isEmpty = s.trashedExpenses.isEmpty && s.trashedSubscriptions.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trash'),
        backgroundColor: forest,
        foregroundColor: cream,
      ),
      body: isEmpty
          ? const EmptyHint('The Trash is empty.\nDeleted items stay here for 7 days.')
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Deleted items stay here for 7 days. Restore them any time before that.'),
                ),
                for (final e in s.trashedExpenses)
                  Card(
                    color: cream,
                    child: ListTile(
                      title: Text(e.name),
                      subtitle: Text(
                        '${pesos(e.phpCents)} · ${formatDate(e.date)}\n${_daysLeft(e.deletedAt!)}',
                      ),
                      isThreeLine: true,
                      trailing: TextButton(
                        onPressed: () => s.restoreExpense(e.id!),
                        child: const Text('Restore'),
                      ),
                    ),
                  ),
                for (final sub in s.trashedSubscriptions)
                  Card(
                    color: cream,
                    child: ListTile(
                      title: Text('${sub.name} (subscription)'),
                      subtitle: Text(
                        '${moneyIn(sub.currency, sub.amountCents)} · ${sub.frequency}\n${_daysLeft(sub.deletedAt!)}',
                      ),
                      isThreeLine: true,
                      trailing: TextButton(
                        onPressed: () => s.restoreSubscription(sub.id!),
                        child: const Text('Restore'),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
