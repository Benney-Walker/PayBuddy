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

    Widget bigAction(String label, IconData icon, Color bg, Color fg, VoidCallback onTap) => Expanded(
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 96),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: fg, size: 26),
                const SizedBox(height: 12),
                Text(
                  label,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.text),
                ),
              ],
            ),
          ),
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
            _FloatCard(app: app, onRefresh: balance),
            const SizedBox(height: 14),
            Row(
              children: [
                tile('Cash-in today', formatCedisShort(s.cashIn), _txns(s.cashInCount)),
                const SizedBox(width: 10),
                tile('Cash-out today', formatCedisShort(s.cashOut), _txns(s.cashOutCount)),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                bigAction('Cash-in', Icons.south, c.inBg, c.inFg, () => openForm(TxnType.cashIn)),
                const SizedBox(width: 10),
                bigAction('Cash-out', Icons.north, c.outBg, c.outFg, () => openForm(TxnType.cashOut)),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => openForm(TxnType.airtime),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      minimumSize: const Size(0, 52),
                    ),
                    icon: const Icon(Icons.phone_android),
                    label: const Text('Airtime'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: balance,
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      minimumSize: const Size(0, 52),
                    ),
                    icon: const Icon(Icons.account_balance_wallet_outlined),
                    label: const Text('Balance check'),
                  ),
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
                  'No transactions yet. Tap Cash-in or Cash-out to start.',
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

  static String _txns(int n) => n == 1 ? '1 txn' : '$n txns';
}

class _FloatCard extends StatelessWidget {
  const _FloatCard({required this.app, required this.onRefresh});
  final AppState app;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final f = app.float;
    final at = app.floatUpdatedAt;
    String updated;
    if (at == null) {
      updated = 'Tap refresh to check';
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
                  'Float balance',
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
          IconButton(
            tooltip: 'Refresh balance',
            onPressed: onRefresh,
            style: IconButton.styleFrom(backgroundColor: const Color(0x14000000), fixedSize: const Size(48, 48)),
            icon: const Icon(Icons.refresh, color: kOnYellow),
          ),
        ],
      ),
    );
  }
}
