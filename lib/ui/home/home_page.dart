import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../form/txn_form_page.dart';
import '../history/history_detail_page.dart';
import '../run/run_page.dart';
import '../settings/security.dart';
import '../widgets.dart';
import 'shell.dart';

/// Page 2: Home.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static String greeting(DateTime t) =>
      t.hour < 12 ? 'Good morning' : (t.hour < 17 ? 'Good afternoon' : 'Good evening');

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    final s = app.today;

    void openForm(TxnType t) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => TxnFormPage(initialType: t)));
    void balance() => runTransaction(context, TxnType.balance);

    Widget tile(String label, String value, String sub) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(fontSize: 12, color: c.muted)),
          ],
        ),
      ),
    );

    // Option C (Ben, 2026-12-18): Cash-in and Cash-out are the big main
    // buttons; Airtime and To agent share a slimmer outlined row below.
    Widget action(Key key, String label, IconData icon, Color bg, Color fg, VoidCallback onTap) => Expanded(
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(icon, color: fg, size: 28),
                const SizedBox(width: 12),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.text),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Widget minor(Key key, String label, IconData icon, Color fg, VoidCallback onTap) => Expanded(
      child: OutlinedButton.icon(
        key: key,
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          minimumSize: const Size(0, 52),
          side: BorderSide(color: fg, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: app.refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(
                    child: Text(greeting(app.now()), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  ),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: c.ok, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text(app.simLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _FloatCard(app: app, onCheck: balance),
            if (app.showLockReminder) ...[const SizedBox(height: 10), _LockReminder(app: app)],
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                tile('Cash-in', formatCedisShort(s.cashIn), _today(s.cashInCount)),
                const SizedBox(width: 8),
                tile('Cash-out', formatCedisShort(s.cashOut), _today(s.cashOutCount)),
                const SizedBox(width: 8),
                tile('Airtime', formatCedisShort(s.airtime), _today(s.airtimeCount)),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                action(
                  const Key('home-cashin'),
                  'Cash-in',
                  Icons.south,
                  c.inBg,
                  c.inFg,
                  () => openForm(TxnType.cashIn),
                ),
                const SizedBox(width: 10),
                action(
                  const Key('home-cashout'),
                  'Cash-out',
                  Icons.north,
                  c.outBg,
                  c.outFg,
                  () => openForm(TxnType.cashOut),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                minor(
                  const Key('home-airtime'),
                  'Airtime',
                  Icons.phone_android,
                  c.airFg,
                  () => openForm(TxnType.airtime),
                ),
                const SizedBox(width: 10),
                minor(
                  const Key('home-toagent'),
                  'To agent',
                  Icons.storefront_outlined,
                  c.agFg,
                  () => openForm(TxnType.toAgent),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text('Recent', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
                TextButton(onPressed: () => HomeShell.goTo(context, HomeShell.history), child: const Text('See all')),
              ],
            ),
            if (app.recent.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No transactions yet. Tap Cash-in, Cash-out, Airtime or To agent to start.',
                  style: TextStyle(fontSize: 14, color: c.muted),
                ),
              ),
            for (final r in app.recent) ...[
              TxnRow(
                r,
                onTap: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => HistoryDetailPage(record: r))),
              ),
              const Divider(),
            ],
          ],
        ),
      ),
    );
  }

  static String _today(int n) => '$n today';
}

class _FloatCard extends StatelessWidget {
  const _FloatCard({required this.app, required this.onCheck});
  final AppState app;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final f = app.float;
    final at = app.floatUpdatedAt;
    String updated;
    if (at == null) {
      updated = 'Tap Check to see it';
    } else {
      final n = app.now();
      final sameDay = at.year == n.year && at.month == n.month && at.day == n.day;
      updated = 'Updated ${sameDay ? DateFormat('HH:mm').format(at) : DateFormat('d MMM, HH:mm').format(at)}';
    }
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: kYellow, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Current balance',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: kOnYellow),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    f == null ? 'GH₵ —' : formatCedis(f),
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: kOnYellow),
                  ),
                ),
                const SizedBox(height: 4),
                Text(updated, style: const TextStyle(fontSize: 12, color: Color(0xFF4A3B00))),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            key: const Key('home-balance'),
            onPressed: onCheck,
            style: FilledButton.styleFrom(
              backgroundColor: kOnYellow,
              foregroundColor: kYellow,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Check'),
          ),
        ],
      ),
    );
  }
}

/// Reminds the agent, a day after each "Later", to protect history with the
/// phone's fingerprint or PIN.
class _LockReminder extends StatelessWidget {
  const _LockReminder({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      key: const Key('lock-reminder'),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.fingerprint, size: 20, color: c.muted),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Protect your transaction history. Ask for your fingerprint or phone PIN before it is deleted or exported.',
                  style: TextStyle(fontSize: 14, height: 1.4),
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: app.snoozeLockReminder, child: const Text('Later')),
              TextButton(onPressed: () => turnOnHistoryLock(context, app), child: const Text('Turn on')),
            ],
          ),
        ],
      ),
    );
  }
}
