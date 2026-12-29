import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../widgets.dart';

/// Settings > Limits (Ben, 29 Dec): an airtime limit and a money limit. An
/// amount at or above one gets a warning on the form; the agent can still
/// go on. Kept on its own small page so Settings stays short.
class LimitsPage extends StatelessWidget {
  const LimitsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    Widget row(String title, String sub, int? limit, bool airtime) => ListTile(
      minTileHeight: 64,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(sub),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            limitText(limit),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: limit == null ? c.muted : c.text),
          ),
          Icon(Icons.chevron_right, color: c.muted),
        ],
      ),
      onTap: () => editLimit(context, app, airtime: airtime),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Limits', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Material(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  row('Airtime limit', 'Airtime', app.settings.airtimeLimit, true),
                  const Divider(),
                  row('Money limit', 'Cash-in, cash-out and to agent', app.settings.moneyLimit, false),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const InfoNote(
              'An amount at or above a limit gets a warning before it starts, to catch typing mistakes. You can still go on.',
            ),
          ],
        ),
      ),
    );
  }
}

String limitText(int? pesewas) => pesewas == null ? 'Off' : formatCedis(pesewas);

/// One limit: an amount at or above it gets an alert on the form.
Future<void> editLimit(BuildContext context, AppState app, {required bool airtime}) async {
  final current = airtime ? app.settings.airtimeLimit : app.settings.moneyLimit;
  final ctl = TextEditingController(text: current == null ? '' : amountForUssd(current));
  String? error;
  // null = cancelled; 0 = turn off; else the new limit in pesewas.
  final v = await showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(airtime ? 'Airtime limit' : 'Money limit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              airtime
                  ? 'Airtime of this amount or more gets an alert before it is sent, to catch typing mistakes.'
                  : 'Cash-in, cash-out and to agent of this amount or more get an alert before they start, to catch typing mistakes.',
              style: TextStyle(fontSize: 14, height: 1.4, color: ctx.c.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('limit-amount'),
              controller: ctl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(errorText: error, prefixText: 'GH₵ ', hintText: airtime ? '100' : '20000'),
            ),
          ],
        ),
        actions: [
          if (current != null) TextButton(onPressed: () => Navigator.pop(ctx, 0), child: const Text('Turn off')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final p = parseAmount(ctl.text);
              if (p == null) {
                setState(() => error = 'Type an amount, like ${airtime ? '100' : '20000'}.');
                return;
              }
              Navigator.pop(ctx, p);
            },
            style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
  if (v == null) return;
  final limit = v == 0 ? null : v;
  airtime ? app.setAirtimeLimit(limit) : app.setMoneyLimit(limit);
}
