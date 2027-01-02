import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'run/run_page.dart';
import 'home/home_page.dart';

/// Tells watchers on Home when pages open and close.
class AppRoutes extends NavigatorObserver {
  final changes = ValueNotifier<int>(0);

  void _bump() => changes.value++;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _bump();
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _bump();
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _bump();
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _bump();
}

final appRoutes = AppRoutes();

/// The morning pop-up (Ben chose C, 2 Jan): the first time PayBuddy opens
/// each day it asks to check both balances, and comes back after each check
/// until both are done, or Later puts it off until tomorrow.
class MorningWatcher extends StatefulWidget {
  const MorningWatcher({super.key, required this.child});
  final Widget child;

  @override
  State<MorningWatcher> createState() => _MorningWatcherState();
}

class _MorningWatcherState extends State<MorningWatcher> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    appRoutes.changes.addListener(_routesChanged);
  }

  @override
  void dispose() {
    appRoutes.changes.removeListener(_routesChanged);
    super.dispose();
  }

  // Back on Home after a check: build again to see whether to ask again.
  void _routesChanged() {
    if (mounted) setState(() {});
  }

  bool get _homeInFront => (ModalRoute.of(context)?.isCurrent ?? true) && TickerMode.valuesOf(context).enabled;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.showMorning && !_open && _homeInFront) {
      _open = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted || !app.showMorning || !_homeInFront) {
          _open = false;
          return;
        }
        final check = await showMorningSheet(context);
        if (!context.mounted) return;
        if (check == null) {
          app.snoozeMorning();
          _open = false;
        } else {
          // The check's page is in front now, so the pop-up won't come back
          // until the agent is on Home again.
          final run = runTransaction(context, check);
          _open = false;
          await run;
        }
      });
    }
    return widget.child;
  }
}

/// Returns the check the agent tapped, or null for Later.
Future<TxnType?> showMorningSheet(BuildContext context) => showModalBottomSheet<TxnType>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (ctx) => const SafeArea(top: false, child: _MorningSheet()),
);

class _MorningSheet extends StatelessWidget {
  const _MorningSheet();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;

    String status(bool today, DateTime? at) {
      if (today) return 'Checked ${DateFormat('HH:mm').format(at!)}';
      if (at == null) return 'Not checked yet';
      return 'Last checked ${DateFormat('d MMM, HH:mm').format(at)}';
    }

    Widget row(String id, String name, bool today, DateTime? at, TxnType check) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(status(today, at), style: TextStyle(fontSize: 13, color: today ? c.ok : c.muted)),
              ],
            ),
          ),
          if (today)
            Icon(Icons.check_circle, key: Key('morning-$id-done'), color: c.ok, size: 30)
          else
            FilledButton(
              key: Key('morning-$id'),
              onPressed: () => Navigator.pop(context, check),
              style: FilledButton.styleFrom(
                backgroundColor: kOnYellow,
                foregroundColor: Colors.white,
                minimumSize: const Size(96, 44),
              ),
              child: const Text('Check'),
            ),
        ],
      ),
    );

    return SingleChildScrollView(
      key: const Key('morning-sheet'),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(HomePage.greeting(app.now()), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            "Check both balances before you start, so PayBuddy works with today's numbers.",
            style: TextStyle(fontSize: 14, height: 1.4, color: c.muted),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                row(
                  'money',
                  'Money balance',
                  app.moneyCheckedToday,
                  app.settings.moneyCheckedAt ?? app.floatUpdatedAt,
                  TxnType.balance,
                ),
                Divider(height: 1, color: c.line),
                row(
                  'airtime',
                  'Airtime balance',
                  app.airtimeCheckedToday,
                  app.settings.airtimeCheckedAt ?? app.airtimeLeftAt,
                  TxnType.airtimeLeft,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('morning-later'),
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(minimumSize: const Size(0, 52), foregroundColor: c.muted),
            child: const Text('Later'),
          ),
        ],
      ),
    );
  }
}
