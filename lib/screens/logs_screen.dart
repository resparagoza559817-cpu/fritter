import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'record_screen.dart';
import 'trash_screen.dart';

class LogsScreen extends StatelessWidget {
  const LogsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final trashCount = s.trashedExpenses.length + s.trashedSubscriptions.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Hint(
          'Tap a category to open it. Use the ⋮ menu on an entry to edit or delete it. Deleted entries wait in Trash for 7 days.',
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TrashScreen()),
            ),
            icon: const Icon(Icons.delete_outline),
            label: Text(trashCount == 0 ? 'Trash' : 'Trash ($trashCount)'),
          ),
        ),
        for (final c in s.categories)
          CategorySection(
            category: c,
            entries: s.expenses.where((e) => e.categoryId == c.id).toList(),
          ),
        if (s.expenses.isEmpty)
          const EmptyHint('No expenses yet. Add one in the Record tab.'),
      ],
    );
  }
}

class CategorySection extends StatelessWidget {
  final ExpenseCategory category;
  final List<Expense> entries;

  const CategorySection({
    super.key,
    required this.category,
    required this.entries,
  });

  @override
  Widget build(BuildContext context) {
    final total = entries.fold<int>(0, (sum, e) => sum + e.phpCents);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(color: forest, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Theme(
        // Hides the default divider lines of ExpansionTile.
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: PageStorageKey<String>('category-${category.id}'),
          initiallyExpanded: category.isPreset && category.name == 'General',
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: forest,
          collapsedIconColor: forest,
          title: Text(
            category.name,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          subtitle: Text('${entries.length} entries · ${pesos(total)}'),
          children: entries.isEmpty
              ? const [
                  Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Nothing here yet'),
                  ),
                ]
              : entries.map((e) => EntryTile(e)).toList(),
        ),
      ),
    );
  }
}

class EntryTile extends StatelessWidget {
  final Expense expense;

  const EntryTile(this.expense, {super.key});

  void _onAction(BuildContext context, String action) {
    if (action == 'edit') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RecordScreen(editing: expense)),
      );
    } else if (action == 'delete') {
      final state = context.read<AppState>();
      final messenger = ScaffoldMessenger.of(context);
      final id = expense.id;
      if (id == null) return;
      state.trashExpense(id);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Moved "${expense.name}" to Trash.'),
          persist: false,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => state.restoreExpense(id),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Divider(height: 1, color: sage),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatDateTime(expense.date),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      expense.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (expense.description.isNotEmpty) Text(expense.description),
                    if (expense.currency == 'USD')
                      Text(
                        '${dollars(expense.amountCents)} at ₱${expense.rate.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(
                  '-${pesos(expense.phpCents)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (action) => _onAction(context, action),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
