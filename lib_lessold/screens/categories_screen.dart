import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

/// Add, rename and delete custom categories. Presets are locked.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        backgroundColor: forest,
        foregroundColor: cream,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final state = context.read<AppState>();
          final name = await promptText(
            context,
            title: 'New category',
            label: 'Category name',
            confirmLabel: 'Add',
          );
          if (name != null) await state.addCategory(name);
        },
        backgroundColor: forest,
        foregroundColor: cream,
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          const Hint(
            'Presets are locked. You can rename or delete your own categories. If you delete one, its expenses move to General.',
          ),
          for (final c in s.categories)
            Card(
              elevation: 0,
              color: cream,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: forest, width: 2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                title: Text(c.name),
                subtitle: Text(c.isPreset ? 'Preset' : 'Custom'),
                trailing: c.isPreset
                    ? const Icon(Icons.lock_outline)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            tooltip: 'Rename',
                            onPressed: () async {
                              final state = context.read<AppState>();
                              final messenger = ScaffoldMessenger.of(context);
                              final name = await promptText(
                                context,
                                title: 'Rename category',
                                label: 'Category name',
                                initial: c.name,
                              );
                              if (name == null) return;
                              final ok = await state.renameCategory(c, name);
                              if (!ok) {
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text('You already have a category with that name.'),
                                  ),
                                );
                              }
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: 'Delete',
                            onPressed: () async {
                              final state = context.read<AppState>();
                              final ok = await confirmDialog(
                                context,
                                title: 'Delete "${c.name}"?',
                                message:
                                    'Its expenses will be moved to General.',
                              );
                              if (ok) await state.deleteCategory(c);
                            },
                          ),
                        ],
                      ),
              ),
            ),
        ],
      ),
    );
  }
}
