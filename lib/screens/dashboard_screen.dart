import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import 'subscriptions_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();

    final thisMonth = s.thisMonthTotal;
    final lastMonth = s.lastMonthTotal;
    final budgets = s.budgets;
    final categorySpending = s.categorySpendingThisMonth;
    final biggestCategory =
        categorySpending.isEmpty ? 1 : categorySpending.first.value;
    final active = s.activeSubscriptions;
    final next = s.nextDueSubscription;
    final dueNow = s.dueCount;
    final recent = s.expenses.take(5).toList();
    final biggest = s.biggestThisMonth;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Hint(
          'This page sums up your spending. It updates whenever you record an expense.',
        ),
        if (budgets.isEmpty)
          const Hint(
            'A budget is a spending limit. You can set a daily, a weekly and a monthly one. Tap Set budgets to start.',
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => showBudgetDialog(context),
            icon: const Icon(Icons.savings_outlined),
            label: Text(budgets.isEmpty ? 'Set budgets' : 'Edit budgets'),
          ),
        ),

        // 1. This month vs last month
        DashCard(
          title: 'This month vs last month',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pesos(thisMonth),
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              Text('Last month: ${pesos(lastMonth)}'),
              const SizedBox(height: 4),
              if (lastMonth == 0)
                const Text('Nothing to compare with last month yet.')
              else
                _ChangeText(thisMonth: thisMonth, lastMonth: lastMonth),
            ],
          ),
        ),

        // 2. Budgets (only the ones that are set)
        if (budgets.isNotEmpty)
          DashCard(
            title: 'Budgets',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Hint('Each bar fills as you spend. It turns red when you go over.'),
                for (var i = 0; i < budgets.length; i++) ...[
                  if (i > 0) const Divider(height: 24),
                  Text(
                    periodName(budgets[i].period),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  _BudgetBody(
                    spent: s.spentFor(budgets[i].period),
                    budget: budgets[i],
                  ),
                ],
              ],
            ),
          ),

        // 3. Spending by category
        DashCard(
          title: 'Spending by category (this month)',
          child: categorySpending.isEmpty
              ? const Text('No spending this month yet.')
              : Column(
                  children: [
                    for (final e in categorySpending)
                      CategoryBar(
                        e.key.name,
                        pesos(e.value),
                        e.value / biggestCategory,
                      ),
                  ],
                ),
        ),

        // 4. Subscriptions
        DashCard(
          title: 'Subscriptions',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Hint(
                'Fritter never logs a subscription by itself. Tap Manage, then Mark as paid when you pay.',
              ),
              if (active.isEmpty)
                const Text('No active subscriptions.')
              else ...[
                Text(
                  '${active.length} active',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text('${pesos(s.monthlySubscriptionCents)} per month'),
                if (next != null) Text('Next: ${next.name}, ${dueText(next.nextDue)}'),
                if (dueNow > 0)
                  Text(
                    '$dueNow due now',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.red.shade700,
                    ),
                  ),
              ],
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SubscriptionsScreen()),
                  ),
                  child: const Text('Manage'),
                ),
              ),
            ],
          ),
        ),

        // 5. Recent expenses
        DashCard(
          title: 'Recent expenses',
          child: recent.isEmpty
              ? const Text('No expenses yet.')
              : Column(
                  children: [
                    for (final e in recent) AmountRow(e.name, pesos(e.phpCents)),
                  ],
                ),
        ),

        // 6. Biggest expense this month
        DashCard(
          title: 'Biggest expense this month',
          child: biggest == null
              ? const Text('No spending this month yet.')
              : AmountRow(biggest.name, pesos(biggest.phpCents)),
        ),
      ],
    );
  }
}

class _ChangeText extends StatelessWidget {
  final int thisMonth;
  final int lastMonth;

  const _ChangeText({required this.thisMonth, required this.lastMonth});

  @override
  Widget build(BuildContext context) {
    final change = (thisMonth - lastMonth) / lastMonth * 100;
    final isUp = change >= 0;
    return Text(
      '${isUp ? '▲' : '▼'} ${change.abs().toStringAsFixed(1)}%',
      style: TextStyle(
        fontWeight: FontWeight.bold,
        // Spending more is "bad" (red), spending less is "good" (green).
        color: isUp ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }
}

class _BudgetBody extends StatelessWidget {
  final int spent;
  final Budget budget;

  const _BudgetBody({required this.spent, required this.budget});

  @override
  Widget build(BuildContext context) {
    final over = spent > budget.amountCents;
    final progress = budget.amountCents == 0
        ? 0.0
        : (spent / budget.amountCents).clamp(0.0, 1.0).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${pesos(spent)} of ${pesos(budget.amountCents)}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: progress,
          minHeight: 12,
          borderRadius: BorderRadius.circular(6),
          color: over ? Colors.red.shade700 : forest,
          backgroundColor: sage,
        ),
        const SizedBox(height: 8),
        Text(
          over
              ? 'Over budget by ${pesos(spent - budget.amountCents)}'
              : '${pesos(budget.amountCents - spent)} left ${periodNow(budget.period)}',
        ),
      ],
    );
  }
}
