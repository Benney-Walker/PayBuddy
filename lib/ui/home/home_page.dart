import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/ready_made.dart';
import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../form/txn_form_page.dart';
import '../run/run_page.dart';
import '../settings/security.dart';
import '../widgets.dart';
import 'more_page.dart';

/// Page 2: Home. Layout B with labelled sections (Ben, 29 Dec): balance card,
/// today's tiles, Money, Airtime & data, then the agent's own shortcuts.
/// More's width once a transaction the agent added sits beside Airtime.
const kMoreSmallWidth = 72.0;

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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
              child: Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(fontSize: 12, color: c.muted)),
          ],
        ),
      ),
    );

    Widget main(Key key, String label, IconData icon, Color bg, Color fg, VoidCallback onTap) => Expanded(
      child: FilledButton.icon(
        key: key,
        onPressed: onTap,
        icon: Icon(icon, color: fg, size: 24),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: c.text,
          minimumSize: const Size(0, 64),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
    );

    final outlined = OutlinedButton.styleFrom(
      foregroundColor: c.text,
      side: BorderSide(color: c.line, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
    );

    Widget square(Key key, String label, IconData icon, Color fg, VoidCallback onTap, {Color? bg}) => Expanded(
      child: OutlinedButton(
        key: key,
        onPressed: onTap,
        style: outlined.copyWith(
          backgroundColor: bg == null ? null : WidgetStatePropertyAll(bg),
          minimumSize: const WidgetStatePropertyAll(Size(0, 72)),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: fg, size: 24),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: const TextStyle(fontSize: 13)),
            ),
          ],
        ),
      ),
    );

    Widget shortcut(ReadyMade r) => OutlinedButton(
      key: Key('shortcut-${r.id}'),
      onPressed: () => openForm(r.type!),
      style: outlined.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(0, 56)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
      ),
      child: Row(
        children: [
          IconBadge(icon: typeLook(context, r.type!).icon, bg: c.dataBg, fg: c.dataFg, size: 36),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                Text(
                  r.tag,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: c.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final shortcuts = app.shortcuts;
    final rowFirst = shortcuts.isEmpty ? null : shortcuts.first;
    final rest = shortcuts.skip(1).toList();

    Widget rowShortcut(ReadyMade r) {
      final look = typeLook(context, r.type!);
      return OutlinedButton(
        key: Key('shortcut-${r.id}'),
        onPressed: () => openForm(r.type!),
        style: outlined.copyWith(
          minimumSize: const WidgetStatePropertyAll(Size(0, 72)),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(look.icon, color: look.fg, size: 24),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(r.name, style: const TextStyle(fontSize: 13)),
            ),
          ],
        ),
      );
    }

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: app.refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          children: [
            SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        greeting(app.now()),
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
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
                          Flexible(
                            child: Text(
                              app.simLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _FloatCard(app: app, onCheck: balance),
            if (app.showLockReminder) ...[const SizedBox(height: 10), _LockReminder(app: app)],
            const SizedBox(height: 12),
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
            const SectionLabel('Money'),
            const SizedBox(height: 8),
            Row(
              children: [
                main(const Key('home-cashin'), 'Cash-in', Icons.south, c.inBg, c.inFg, () => openForm(TxnType.cashIn)),
                const SizedBox(width: 10),
                main(
                  const Key('home-cashout'),
                  'Cash-out',
                  Icons.north,
                  c.outBg,
                  c.outFg,
                  () => openForm(TxnType.cashOut),
                ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('home-toagent'),
              onPressed: () => openForm(TxnType.toAgent),
              icon: Icon(Icons.swap_horiz, color: c.agFg, size: 22),
              label: const Text('To agent'),
              style: outlined.copyWith(minimumSize: const WidgetStatePropertyAll(Size(double.infinity, 56))),
            ),
            const SizedBox(height: 14),
            const SectionLabel('Airtime & data'),
            const SizedBox(height: 8),
            // Ben, 29 Dec: Airtime keeps a fixed size and More fills the rest
            // of the row. The first transaction the agent adds from More joins
            // this row and More shrinks to a small square; any others go
            // under "Your shortcuts".
            LayoutBuilder(
              builder: (context, box) {
                final third = (box.maxWidth - 16) / 3;
                final more = OutlinedButton(
                  key: const Key('home-more'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MorePage())),
                  style: outlined.copyWith(
                    backgroundColor: WidgetStatePropertyAll(c.surface),
                    minimumSize: const WidgetStatePropertyAll(Size(0, 72)),
                    padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
                  ),
                  child: rowFirst == null
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.grid_view_rounded, color: c.text, size: 24),
                            const SizedBox(width: 8),
                            const Flexible(child: Text('More', style: TextStyle(fontSize: 14))),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.grid_view_rounded, color: c.text, size: 22),
                            const SizedBox(height: 4),
                            const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('More', style: TextStyle(fontSize: 13)),
                            ),
                          ],
                        ),
                );
                return Row(
                  children: [
                    SizedBox(
                      width: third,
                      child: Row(
                        children: [
                          square(
                            const Key('home-airtime'),
                            'Airtime',
                            Icons.phone_android,
                            c.airFg,
                            () => openForm(TxnType.airtime),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (rowFirst == null)
                      Expanded(child: more)
                    else ...[
                      Expanded(child: rowShortcut(rowFirst)),
                      const SizedBox(width: 8),
                      SizedBox(width: kMoreSmallWidth, child: more),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            const SectionLabel('Your shortcuts'),
            // Two per row; just the label until the agent adds a second one.
            for (var i = 0; i < rest.length; i += 2) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: shortcut(rest[i])),
                  const SizedBox(width: 8),
                  Expanded(child: i + 1 < rest.length ? shortcut(rest[i + 1]) : const SizedBox()),
                ],
              ),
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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(color: kYellow, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
                ),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Check'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Wraps on small phones or with large text.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(updated, style: const TextStyle(fontSize: 12, color: Color(0xFF4A3B00))),
                OutlinedButton.icon(
                  key: const Key('home-commission'),
                  onPressed: () => runTransaction(context, TxnType.commission),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kOnYellow,
                    side: const BorderSide(color: kOnYellow, width: 1.5),
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  icon: const Icon(Icons.monetization_on_outlined, size: 18),
                  label: const FittedBox(fit: BoxFit.scaleDown, child: Text('Check commission')),
                ),
              ],
            ),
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
