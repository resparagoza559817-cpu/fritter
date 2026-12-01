import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../cloud/cloud_expenses_screen.dart';
import 'categories_screen.dart';
import 'welcome_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  Future<void> _addProfile(BuildContext context) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final name = await promptText(
      context,
      title: 'New profile',
      label: 'Name',
      confirmLabel: 'Create',
    );
    if (name == null) return;
    final ok = await state.createProfile(name);
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('There is already a profile with that name.')),
      );
    }
  }

  Future<void> _deleteProfile(BuildContext context, int id, String name) async {
    final state = context.read<AppState>();
    final navigator = Navigator.of(context);
    final ok = await confirmDialog(
      context,
      title: 'Delete "$name"?',
      message: 'All of this profile\'s expenses, categories and subscriptions will be removed for good.',
    );
    if (!ok) return;
    await state.deleteProfile(id);
    if (state.current == null) {
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
    }
  }

  Future<void> _refreshRate(BuildContext context) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await state.refreshRate();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Exchange rate updated.' : 'No internet. Using the last saved rate.',
        ),
      ),
    );
  }

  Future<void> _toggleReminders(BuildContext context, bool on) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final allowed = await state.setReminders(on);
    if (on && !allowed) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Notifications are blocked. Allow them for Fritter in your phone settings.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final updated = s.rateUpdated;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Center(
          child: Text(
            'Fritter',
            style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
          ),
        ),
        const Center(child: Text('v0.1 · made with Flutter')),
        const SizedBox(height: 8),
        const Text(
          'Track your expenses and subscriptions. Everything stays on this device.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),

        const Text(
          'Profiles',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Hint(
          'Each profile is its own save file with its own expenses. Tap a profile to switch to it.',
        ),
        for (final p in s.profiles)
          Card(
            elevation: 0,
            color: p.id == s.current?.id ? sage : cream,
            shape: RoundedRectangleBorder(
              side: const BorderSide(color: forest, width: 2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              title: Text(
                p.id == s.current?.id ? '${p.name} (Current)' : p.name,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              onTap: () => context.read<AppState>().switchProfile(p.id),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Delete profile',
                onPressed: () => _deleteProfile(context, p.id, p.name),
              ),
            ),
          ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonal(
            onPressed: () => _addProfile(context),
            child: const Text('Add profile'),
          ),
        ),
        const SizedBox(height: 24),

        const Text(
          'Settings',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.category_outlined),
          title: const Text('Manage categories'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CategoriesScreen()),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.cloud_outlined),
          title: const Text('Cloud records (Firestore)'),
          subtitle: const Text('Add, edit and delete records saved online.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CloudExpensesScreen()),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.help_outline),
          title: const Text('Show hints'),
          subtitle: const Text('Small grey explanations under things. Turn off once you know the app.'),
          value: s.showHints,
          onChanged: (v) => context.read<AppState>().setShowHints(v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.notifications_outlined),
          title: const Text('Subscription reminders'),
          subtitle: Text(
            s.remindersSupported
                ? 'A notification the day before, on the due date, and when a subscription is overdue.'
                : 'Reminders only work in the Android app.',
          ),
          value: s.remindersOn,
          onChanged: !s.remindersSupported
              ? null
              : (v) => _toggleReminders(context, v),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.currency_exchange),
          title: Text('1 USD = ₱${s.usdRate.toStringAsFixed(2)}'),
          subtitle: Text(
            updated == null
                ? 'Default rate (not updated yet). Used to convert USD entries to pesos.'
                : 'Updated ${formatDateTime(updated)}. Used to convert USD entries to pesos.',
          ),
          trailing: IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Update rate',
            onPressed: () => _refreshRate(context),
          ),
        ),
      ],
    );
  }
}
