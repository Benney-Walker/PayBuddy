import 'package:flutter/material.dart';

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

class _HomeShellState extends State<HomeShell> with SingleTickerProviderStateMixin {
  int _tab = 0;
  double _from = 0; // which side the new tab comes from: 1 right, -1 left
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    value: 1,
  );

  void _select(int i) {
    if (i == _tab) return;
    setState(() {
      _from = i > _tab ? 1 : -1;
      _tab = i;
    });
    // The new tab slides in from its side of the bar (Ben, 1 Jan).
    if (!MediaQuery.of(context).disableAnimations) _slide.forward(from: 0);
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AnimatedBuilder(
      animation: _slide,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_slide.value);
        return FractionalTranslation(
          translation: Offset(_from * 0.2 * (1 - t), 0),
          child: Opacity(opacity: 0.4 + 0.6 * t, child: child),
        );
      },
      child: IndexedStack(index: _tab, children: const [HomePage(), HistoryPage(), ReportsPage(), SettingsPage()]),
    ),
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
