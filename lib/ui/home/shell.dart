import 'package:material_ui/material_ui.dart';

import '../history/history_page.dart';
import '../reports/reports_page.dart';
import '../settings/settings_page.dart';
import 'home_page.dart';

/// Bottom navigation: Home, History, Reports, Settings.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// Switches to a tab from inside a page ("See all" on Home).
  static void goTo(BuildContext context, int tab) => context.findAncestorStateOfType<_HomeShellState>()?._select(tab);

  static const home = 0, history = 1, reports = 2, settings = 3;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  void _select(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(index: _tab, children: const [HomePage(), HistoryPage(), ReportsPage(), SettingsPage()]),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: _select,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
        NavigationDestination(icon: Icon(Icons.history), label: 'History'),
        NavigationDestination(
          icon: Icon(Icons.bar_chart_outlined),
          selectedIcon: Icon(Icons.bar_chart),
          label: 'Reports',
        ),
        NavigationDestination(icon: Icon(Icons.tune_outlined), selectedIcon: Icon(Icons.tune), label: 'Settings'),
      ],
    ),
  );
}
