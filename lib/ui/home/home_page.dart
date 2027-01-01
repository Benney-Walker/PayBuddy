import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../form/txn_form_page.dart';
import '../opening_intro.dart';
import '../run/run_page.dart';
import '../settings/limits_page.dart';
import '../settings/security.dart';
import '../widgets.dart';
import 'more_page.dart';

/// Buttons in one row of Airtime & data.
const kHomeRowSize = 4;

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

    // One button of the Airtime & data grid. Two-word labels take two
    // lines, and shrink rather than break inside a word.
    Widget cell(Key key, String label, IconData icon, Color fg, VoidCallback onTap, {Color? bg, Widget? tag}) =>
        OutlinedButton(
          key: key,
          onPressed: onTap,
          style: outlined.copyWith(
            backgroundColor: bg == null ? null : WidgetStatePropertyAll(bg),
            minimumSize: const WidgetStatePropertyAll(Size(0, 76)),
            padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4, vertical: 6)),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fg, size: 22),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label.replaceFirst(' ', '\n'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, height: 1.2),
                ),
              ),
              if (tag != null) ...[const SizedBox(height: 3), FittedBox(fit: BoxFit.scaleDown, child: tag)],
            ],
          ),
        );

    // Ben's pick, 30 Dec: a coloured tag says how a bundle is paid.
    Widget payTag(TxnType t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(color: t.paidByAirtime ? c.airBg : kYellow, borderRadius: BorderRadius.circular(9)),
      child: Text(
        t.paidByAirtime ? 'Airtime' : 'MoMo',
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: t.paidByAirtime ? c.airFg : kOnYellow),
      ),
    );

    // Ben, 29 Dec: four buttons to a row. Airtime comes first and keeps its
    // size, then whatever the agent added from More, in the order added. More
    // is always last and fills what is left of its row; once a row has four,
    // More moves to the next one.
    final items = [
      cell(const Key('home-airtime'), 'Airtime', Icons.phone_android, c.airFg, () => openForm(TxnType.airtime)),
      for (final r in app.shortcuts)
        cell(
          Key('shortcut-${r.id}'),
          // The tag takes the second line: "Data", "Midnight".
          r.type!.isBundle ? r.name.replaceFirst(' bundle', '') : r.name,
          typeLook(context, r.type!).icon,
          typeLook(context, r.type!).fg,
          () => openForm(r.type!),
          tag: r.type!.isBundle ? payTag(r.type!) : null,
        ),
    ];
    final more = cell(
      const Key('home-more'),
      'More',
      Icons.grid_view_rounded,
      c.text,
      () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MorePage())),
      bg: c.surface,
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
            // One reminder at a time: limits first.
            if (app.showLimitsReminder) ...[
              const SizedBox(height: 10),
              _LimitsReminder(app: app),
            ] else if (app.showLockReminder) ...[
              const SizedBox(height: 10),
              _LockReminder(app: app),
            ],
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
            LayoutBuilder(
              builder: (context, box) {
                const gap = 8.0;
                final one = (box.maxWidth - gap * (kHomeRowSize - 1)) / kHomeRowSize;
                return Column(
                  children: [
                    for (var i = 0; i <= items.length; i += kHomeRowSize) ...[
                      if (i > 0) const SizedBox(height: gap),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (n, item) in items.skip(i).take(kHomeRowSize).indexed) ...[
                              if (n > 0) const SizedBox(width: gap),
                              SizedBox(width: one, child: item),
                            ],
                            if (items.length - i < kHomeRowSize) ...[
                              if (items.length > i) const SizedBox(width: gap),
                              Expanded(child: more),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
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
    // Many phones are 360 wide: there the commission button drops its icon, so
    // it still fits beside the airtime left.
    final narrow = MediaQuery.sizeOf(context).width < 385;
    final f = app.float;
    final at = app.floatUpdatedAt;
    final left = app.airtimeLeft;
    String? updated;
    if (at != null) {
      final n = app.now();
      final sameDay = at.year == n.year && at.month == n.month && at.day == n.day;
      updated = DateFormat(sameDay ? 'HH:mm' : 'd MMM, HH:mm').format(at);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: kYellow, borderRadius: BorderRadius.circular(20)),
      key: balanceCardKey, // the opening animation lands here
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Current balance',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: kOnYellow),
                        ),
                        if (updated != null)
                          Text(
                            updated,
                            semanticsLabel: 'Updated $updated',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF4A3B00)),
                          ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        f == null ? 'GH₵ —' : formatCedis(f),
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: kOnYellow),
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
                  minimumSize: const Size(0, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
                ),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Check'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Wraps on small phones or with large text. Option C (Ben, 30 Dec):
          // airtime left beside Check commission, so the card stays short.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        app.airtimeIsLow
                            ? Container(
                                key: const Key('airtime-low'),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                                child: const Text(
                                  'Airtime low',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFB3261E)),
                                ),
                              )
                            : const Text(
                                'Airtime left',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: kOnYellow),
                              ),
                        Text(
                          left == null ? 'GH₵ —' : formatCedis(left),
                          key: const Key('airtime-left'),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: kOnYellow),
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      key: const Key('home-airtime-left'),
                      tooltip: 'Check airtime left',
                      onPressed: () => runTransaction(context, TxnType.airtimeLeft),
                      style: IconButton.styleFrom(
                        foregroundColor: kOnYellow,
                        side: const BorderSide(color: kOnYellow, width: 1.5),
                        fixedSize: const Size(40, 40),
                        minimumSize: const Size(40, 40),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.refresh, size: 18),
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  key: const Key('home-commission'),
                  onPressed: () => runTransaction(context, TxnType.commission),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kOnYellow,
                    side: const BorderSide(color: kOnYellow, width: 1.5),
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 12),
                    textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  icon: narrow ? null : const Icon(Icons.monetization_on_outlined, size: 18),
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

/// Option A (Ben, 30 Dec): limits aren't required, so Home keeps asking.
class _LimitsReminder extends StatelessWidget {
  const _LimitsReminder({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      key: const Key('limits-reminder'),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: c.warnBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.warn.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Row(
        children: [
          Icon(Icons.shield_outlined, size: 22, color: c.warn),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Set your limits', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                SizedBox(height: 2),
                Text('They warn you before a mistyped amount goes out.', style: TextStyle(fontSize: 12, height: 1.35)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LimitsPage())),
                style: FilledButton.styleFrom(
                  backgroundColor: c.text,
                  foregroundColor: Theme.of(context).scaffoldBackgroundColor,
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                child: const Text('Set now'),
              ),
              TextButton(
                onPressed: app.snoozeLimitsReminder,
                style: TextButton.styleFrom(minimumSize: const Size(0, 36), foregroundColor: c.muted),
                child: const Text('Later'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
