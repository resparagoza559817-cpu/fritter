import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import 'about_screen.dart';
import 'dashboard_screen.dart';
import 'logs_screen.dart';
import 'record_screen.dart';

/// Header + bottom navigation with the four tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _index;

  @override
  void initState() {
    super.initState();
    // A brand-new profile starts on Record. After that, always the Dashboard.
    final state = context.read<AppState>();
    final isNew = state.expenses.isEmpty && state.subscriptions.isEmpty;
    _index = isNew ? 1 : 0;
  }

  @override
  Widget build(BuildContext context) {
    final profileName = context.watch<AppState>().current?.name ?? '';

    final pages = <Widget>[
      const DashboardScreen(),
      RecordScreen(onFirstEntry: () => setState(() => _index = 0)),
      const LogsScreen(),
      const AboutScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Fritter',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: forest,
        foregroundColor: cream,
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(profileName),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        indicatorColor: sage,
        backgroundColor: cream,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.edit_note), label: 'Record'),
          NavigationDestination(
              icon: Icon(Icons.visibility_outlined), label: 'Logs'),
          NavigationDestination(icon: Icon(Icons.info_outline), label: 'About'),
        ],
      ),
    );
  }
}
