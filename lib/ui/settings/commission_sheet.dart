import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

/// Commission rates the agent enters, used for the estimate on Reports.
class CommissionSheet extends StatefulWidget {
  const CommissionSheet({super.key});

  @override
  State<CommissionSheet> createState() => _CommissionSheetState();
}

class _CommissionSheetState extends State<CommissionSheet> {
  late final _fields = {
    for (final t in const [TxnType.cashIn, TxnType.cashOut])
      t: (
        pct: TextEditingController(text: _pct(context.read<AppState>().commission(t))),
        max: TextEditingController(text: _max(context.read<AppState>().commission(t))),
      ),
  };
  String? _error;

  static String _pct(CommissionRate? r) => r == null ? '' : '${r.percent}';
  static String _max(CommissionRate? r) => r?.maxPerTxn == null ? '' : amountForUssd(r!.maxPerTxn!);

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.pct.dispose();
      f.max.dispose();
    }
    super.dispose();
  }

  void _save() {
    final app = context.read<AppState>();
    final out = <TxnType, CommissionRate?>{};
    for (final e in _fields.entries) {
      final pctText = e.value.pct.text.trim();
      if (pctText.isEmpty) {
        out[e.key] = null;
        continue;
      }
      final pct = double.tryParse(pctText);
      if (pct == null || pct < 0 || pct > 100) {
        setState(() => _error = 'Enter the ${e.key.label.toLowerCase()} percent as a number, like 0.5.');
        return;
      }
      final maxText = e.value.max.text.trim();
      final max = maxText.isEmpty ? null : parseAmount(maxText);
      if (maxText.isNotEmpty && max == null) {
        setState(() => _error = 'Enter the ${e.key.label.toLowerCase()} maximum in cedis, like 10.');
        return;
      }
      out[e.key] = CommissionRate(percent: pct, maxPerTxn: max);
    }
    out.forEach(app.setCommission);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    InputDecoration dec(String label, {String? prefix, String? suffix}) =>
        InputDecoration(labelText: label, prefixText: prefix, suffixText: suffix, isDense: true);
    final number = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Commission rates', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                'Enter the rates from your agent agreement. They are only used for the commission estimate on Reports.',
                style: TextStyle(fontSize: 14, height: 1.45, color: c.muted),
              ),
              for (final e in _fields.entries) ...[
                const SizedBox(height: 16),
                Text(e.key.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: e.value.pct,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: number,
                        decoration: dec('Percent', suffix: '%'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: e.value.max,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: number,
                        decoration: dec('Max per txn', prefix: 'GH₵ '),
                      ),
                    ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: c.err, fontSize: 14)),
              ],
              const SizedBox(height: 20),
              FilledButton(onPressed: _save, child: const Text('Save rates')),
            ],
          ),
        ),
      ),
    );
  }
}
