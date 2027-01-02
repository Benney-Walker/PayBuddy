import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../form/txn_form_page.dart';
import '../guide/guide.dart';
import '../morning_check.dart';
import '../opening_intro.dart';
import '../run/run_page.dart';
import '../settings/limits_page.dart';
import '../settings/security.dart';
import '../top_up.dart';
import '../widgets.dart';
import 'more_page.dart';

/// Buttons in one row of Custom operations.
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

    Widget main(String guideId, Key key, String label, IconData icon, Color bg, Color fg, VoidCallback onTap) =>
        Expanded(
          child: GuideTarget(
            id: guideId,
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
          ),
        );

    final outlined = OutlinedButton.styleFrom(
      foregroundColor: c.text,
      side: BorderSide(color: c.line, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
    );

    // One button of the Custom operations grid. Two-word labels take two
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

    String capitalise(String w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}';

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
          // The tag takes the second line: "Data", "Midnight". A check is just
          // its subject: "Commission".
          r.type!.isBundle
              ? r.name.replaceFirst(' bundle', '')
              : (r.type!.isCheck ? capitalise(r.name.replaceFirst('Check ', '')) : r.name),
          typeLook(context, r.type!).icon,
          typeLook(context, r.type!).fg,
          // A check has no form: it runs straight away, as it did on the card.
          () => r.type!.isCheck ? runTransaction(context, r.type!) : openForm(r.type!),
          tag: r.type!.isBundle ? payTag(r.type!) : null,
        ),
    ];
    final more = GuideTarget(
      id: 'more',
      child: cell(
        const Key('home-more'),
        'More',
        Icons.grid_view_rounded,
        c.text,
        () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MorePage())),
        bg: c.surface,
      ),
    );

    return SafeArea(
      child: GuideTarget(
        id: 'home',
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
              TopUpWatcher(
                child: MorningWatcher(
                  child: _FloatCard(app: app, onCheck: balance),
                ),
              ),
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
                  main(
                    'cash-in',
                    const Key('home-cashin'),
                    'Cash-in',
                    Icons.south,
                    c.inBg,
                    c.inFg,
                    () => openForm(TxnType.cashIn),
                  ),
                  const SizedBox(width: 10),
                  main(
                    'cash-out',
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
              GuideTarget(
                id: 'to-agent',
                child: OutlinedButton.icon(
                  key: const Key('home-toagent'),
                  onPressed: () => openForm(TxnType.toAgent),
                  icon: Icon(Icons.swap_horiz, color: c.agFg, size: 22),
                  label: const Text('To agent'),
                  style: outlined.copyWith(minimumSize: const WidgetStatePropertyAll(Size(double.infinity, 56))),
                ),
              ),
              const SizedBox(height: 14),
              // Ben, 1 Jan: it also holds checks like Commission now, not only airtime and data.
              const SectionLabel('Custom operations'),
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
      ),
    );
  }

  static String _today(int n) => '$n today';
}

/// The yellow card (option C, Ben 1 Jan): money on top, airtime below, each
/// with its own check, and Top up airtime beside the airtime check.
class _FloatCard extends StatelessWidget {
  const _FloatCard({required this.app, required this.onCheck});
  final AppState app;
  final VoidCallback onCheck;

  String? _when(DateTime? at) {
    if (at == null) return null;
    final n = app.now();
    final sameDay = at.year == n.year && at.month == n.month && at.day == n.day;
    return DateFormat(sameDay ? 'HH:mm' : 'd MMM, HH:mm').format(at);
  }

  Widget _label(String text, {String? when, bool low = false}) => Wrap(
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: kOnYellow),
      ),
      if (low)
        Container(
          key: const Key('airtime-low'),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
          child: const Text(
            'Low',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFB3261E)),
          ),
        )
      else if (when != null)
        Text(
          when,
          semanticsLabel: 'Updated $when',
          style: const TextStyle(fontSize: 12, color: Color(0xFF4A3B00)),
        ),
    ],
  );

  Widget _amount(int? pesewas, double size, {Key? key}) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(
      pesewas == null ? 'GH₵ —' : formatCedis(pesewas),
      key: key,
      style: TextStyle(fontSize: size, height: 1.15, fontWeight: FontWeight.w700, color: kOnYellow),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dark = FilledButton.styleFrom(
      backgroundColor: kOnYellow,
      foregroundColor: kYellow,
      minimumSize: const Size(0, 40),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 11),
      decoration: BoxDecoration(color: kYellow, borderRadius: BorderRadius.circular(20)),
      key: balanceCardKey, // the opening animation lands here
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Balances',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: kOnYellow),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GuideTarget(
                      id: 'money',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('Money balance', when: _when(app.floatUpdatedAt)),
                          _amount(app.float, 24),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              GuideTarget(
                id: 'money-check',
                child: FilledButton.icon(
                  key: const Key('home-balance'),
                  onPressed: onCheck,
                  style: dark,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Check'),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Container(height: 1, color: kOnYellow.withValues(alpha: 0.25)),
          ),
          _label('Airtime balance', when: _when(app.airtimeLeftAt), low: app.airtimeIsLow),
          _amount(app.airtimeLeft, 19, key: const Key('airtime-left')),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: GuideTarget(
                  id: 'airtime-check',
                  child: OutlinedButton.icon(
                    key: const Key('home-airtime-left'),
                    onPressed: () => runTransaction(context, TxnType.airtimeLeft),
                    style: dark.copyWith(
                      backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
                      foregroundColor: const WidgetStatePropertyAll(kOnYellow),
                      side: const WidgetStatePropertyAll(BorderSide(color: kOnYellow, width: 1.5)),
                    ),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const FittedBox(fit: BoxFit.scaleDown, child: Text('Check airtime')),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GuideTarget(
                  id: 'top-up',
                  child: FilledButton.icon(
                    key: const Key('home-top-up'),
                    onPressed: () => topUpAirtime(context),
                    style: dark,
                    icon: const Icon(Icons.add, size: 18),
                    label: const FittedBox(fit: BoxFit.scaleDown, child: Text('Top up airtime')),
                  ),
                ),
              ),
            ],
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
