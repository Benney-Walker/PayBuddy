import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../form/txn_form_page.dart';
import '../widgets.dart';

/// Page 6c: everything saved about one transaction.
class HistoryDetailPage extends StatefulWidget {
  const HistoryDetailPage({super.key, required this.record});
  final TxnRecord record;

  @override
  State<HistoryDetailPage> createState() => _HistoryDetailPageState();
}

class _HistoryDetailPageState extends State<HistoryDetailPage> {
  late TxnRecord _r = widget.record;

  Future<void> _settle(bool wentThrough) async {
    final r = await context.read<AppState>().settle(_r, wentThrough: wentThrough);
    if (mounted) setState(() => _r = r);
  }

  void _copyId() {
    Clipboard.setData(ClipboardData(text: _r.txnId!));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Transaction ID copied')));
  }

  void _repeat() => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => TxnFormPage(initialType: _r.type, number: _r.number, amount: _r.amount),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = _r;
    final look = typeLook(context, r.type);
    final balance = r.type == TxnType.balance;

    final rows = <(String, String)>[
      if (r.type == TxnType.fromAgent) ('From', r.customerName ?? 'Unknown'),
      if (!balance && r.type != TxnType.airtime && r.type != TxnType.toAgent && r.type != TxnType.fromAgent)
        ('Customer', displayName(r.customerName)),
      if (!balance && r.number.isNotEmpty) ('Number', formatNumber(r.number)),
      if (r.txnId != null) ('Transaction ID', r.txnId!),
      ('Date and time', DateFormat('d MMM yyyy, HH:mm').format(r.createdAt)),
      if (r.balanceAfter != null) ('Float after', formatCedis(r.balanceAfter!)),
      if (r.simLabel.isNotEmpty) ('Dialled from', r.simLabel),
      if (r.note != null) ('Note', r.note!),
    ];

    Widget? actions;
    if (r.status == TxnStatus.needsCheck && !balance) {
      actions = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Check your SMS from the network, then tell the app what happened.',
            style: TextStyle(fontSize: 14, height: 1.45, color: c.warn),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: () => _settle(false), child: const Text('It failed')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(onPressed: () => _settle(true), child: const Text('It went through')),
              ),
            ],
          ),
        ],
      );
    } else if (!balance) {
      actions = Row(
        children: [
          Expanded(
            child: OutlinedButton(onPressed: r.txnId == null ? null : _copyId, child: const Text('Copy ID')),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(onPressed: _repeat, child: const Text('Repeat')),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaction', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: look.bg, shape: BoxShape.circle),
                    child: Text(
                      look.sym,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: look.fg),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            r.amount == null ? '—' : formatCedis(r.amount!),
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${r.type.label} · ${r.status.label}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: statusColor(context, r.status),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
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
              const SizedBox(height: 18),
              RawMessage(r.rawMessage, initiallyExpanded: true),
              if (actions != null) ...[const SizedBox(height: 28), actions],
            ],
          ),
        ),
      ),
    );
  }
}
