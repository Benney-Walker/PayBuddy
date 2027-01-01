import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../state/txn_run.dart';
import '../../theme/app_theme.dart';
import '../form/txn_form_page.dart';
import '../run/run_page.dart';
import '../widgets.dart';

/// Page 5: the result of a transaction: success, failed, or not confirmed
/// ("Needs check" until the agent says whether it went through).
class ResultPage extends StatefulWidget {
  const ResultPage({super.key, required this.record});
  final TxnRecord record;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  late TxnRecord _r = widget.record;

  String _when(DateTime t, DateTime now) {
    final sameDay = t.year == now.year && t.month == now.month && t.day == now.day;
    return sameDay ? 'Today, ${DateFormat('HH:mm').format(t)}' : DateFormat('d MMM, HH:mm').format(t);
  }

  void _openForm() => Navigator.of(context).pushReplacement(
    MaterialPageRoute(
      builder: (_) => TxnFormPage(initialType: _r.type, number: _r.number, amount: _r.amount, reference: _r.reference),
    ),
  );

  void _balanceAgain() => runTransaction(context, _r.type, replaceRoute: true);

  Future<void> _settle(bool wentThrough) async {
    final r = await context.read<AppState>().settle(_r, wentThrough: wentThrough);
    if (mounted) setState(() => _r = r);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    final r = _r;
    final balance = r.type.isCheck;
    final commission = r.type == TxnType.commission;
    final airtimeLeft = r.type == TxnType.airtimeLeft;
    final what = r.type.label;

    late final String title;
    late final IconData icon;
    late final Color iconBg, iconFg;
    String? note;
    Color? noteBg, noteFg;
    switch (r.status) {
      case TxnStatus.done:
        title = commission ? 'Commission checked' : (balance ? 'Balance checked' : '$what successful');
        icon = Icons.check;
        iconBg = c.okBg;
        iconFg = c.ok;
        if (r.note != null && r.note!.startsWith('Marked')) note = r.note;
        noteBg = c.okBg;
        noteFg = c.ok;
      case TxnStatus.failed:
        title = '$what failed';
        icon = Icons.close;
        iconBg = c.errBg;
        iconFg = c.err;
        note = r.note?.startsWith('Marked') == true
            ? r.note
            : '${r.note ?? 'The network said it failed.'} No money moved.';
        noteBg = c.errBg;
        noteFg = c.err;
      case TxnStatus.needsCheck:
        final momo = r.note == kMomoPromptNote;
        final waiting = r.note == kWaitingNote || momo;
        title = momo
            ? 'Approve the Mobile Money prompt'
            : waiting
            ? 'Waiting for the customer'
            : 'Result not confirmed';
        icon = waiting ? Icons.hourglass_top : Icons.priority_high;
        iconBg = c.warnBg;
        iconFg = c.warn;
        note = waiting || r.note == kBundleUnclearNote || r.note == kAirtimeBundleNote || r.note == kLostAfterPinNote
            ? r.note
            : balance
            ? 'The app could not read the ${airtimeLeft
                  ? 'airtime left'
                  : commission
                  ? 'commission'
                  : 'balance'} from the network message.'
            : 'The app could not read the final message. Check your SMS from the network before you try again, so the customer is not served twice.';
        noteBg = c.warnBg;
        noteFg = c.warn;
    }

    final available = commission && r.rawMessage.isNotEmpty ? app.parser.availableCommission(r.rawMessage) : null;
    final rows = <(String, String)>[
      if (r.txnId != null) ('Transaction ID', r.txnId!),
      if (commission && r.status == TxnStatus.done && r.amount != null) ('Commission', formatCedis(r.amount!)),
      if (commission && available != null && available != r.amount) ('Available commission', formatCedis(available)),
      if (r.status == TxnStatus.done && r.balanceAfter != null)
        (balance ? 'Balance' : 'New balance', formatCedis(r.balanceAfter!)),
      if (r.status != TxnStatus.done && app.float != null && !commission && !airtimeLeft)
        ('Balance', formatCedis(app.float!)),
      if (r.status == TxnStatus.needsCheck && !balance) ('Status in History', 'Needs check'),
      ('Time', _when(r.createdAt, app.now())),
      ('Dialled from', r.simLabel),
    ];

    final (second, secondAction, primary, primaryAction) = switch (r.status) {
      TxnStatus.done =>
        balance
            ? ('Check again', _balanceAgain, 'Done', () => Navigator.pop(context))
            : ('Repeat', _openForm, 'Done', () => Navigator.pop(context)),
      TxnStatus.failed =>
        balance
            ? ('Done', () => Navigator.pop(context), 'Try again', _balanceAgain)
            : ('Done', () => Navigator.pop(context), 'Try again', _openForm),
      TxnStatus.needsCheck =>
        balance
            ? ('Done', () => Navigator.pop(context), 'Try again', _balanceAgain)
            : ('It failed', () => _settle(false), 'It went through', () => _settle(true)),
    };

    final subtitle = balance
        ? r.simLabel
        : r.type == TxnType.airtime
        ? 'Airtime to ${formatNumber(r.number)}'
        : r.type.isBundle
        ? '${r.type.label} for ${formatNumber(r.number)}'
        : r.type == TxnType.toAgent
        ? 'Paid to agent ${formatNumber(r.number)}'
        : '${r.type.label} ${r.type == TxnType.cashIn ? 'to' : 'from'} ${displayName(r.customerName)} · ${formatNumber(r.number)}';
    final amount = balance && !commission ? r.balanceAfter ?? r.amount : r.amount;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: IconBadge(icon: icon, bg: iconBg, fg: iconFg, size: 72),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              if (amount != null) ...[
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(formatCedis(amount), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: c.muted),
              ),
              if (note != null) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(color: noteBg, borderRadius: BorderRadius.circular(14)),
                  child: Text(note, style: TextStyle(fontSize: 14, height: 1.5, color: noteFg)),
                ),
              ],
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      if (i > 0) const Divider(),
                      KeyValueRow(rows[i].$1, rows[i].$2),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Needs check: MTN's own words help the agent decide, so show them open.
              RawMessage(r.rawMessage, initiallyExpanded: r.status == TxnStatus.needsCheck),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: secondAction, child: Text(second)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(onPressed: primaryAction, child: Text(primary)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
