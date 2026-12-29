import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/flow_script.dart';
import '../../core/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../widgets.dart';

/// The built-in flow scripts. Read-only: flows change with app updates.
class FlowListPage extends StatelessWidget {
  const FlowListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flow scripts', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (i, s) in app.flows.all.indexed) ...[
                    if (i > 0) const Divider(),
                    ListTile(
                      minTileHeight: 64,
                      title: Text('${_title(app, s)} flow', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(_subtitle(s)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock_outline, size: 18, color: c.muted, semanticLabel: 'Locked'),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () =>
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => FlowPage(scriptId: s.id))),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            const InfoNote(
              'These flows are built into PayBuddy and locked, so they can\'t be changed by mistake. They are updated with the app.',
              icon: Icons.lock_outline,
            ),
            const SizedBox(height: 10),
            if (app.flows.all.any((s) => s.placeholder))
              const InfoNote(
                'Menu texts marked "Example" are guesses. They must be checked against a real *171# session before agents use them.',
                icon: Icons.warning_amber_rounded,
              ),
          ],
        ),
      ),
    );
  }

  static String _subtitle(FlowScript s) {
    final parts = ['Version ${s.version}', if (s.placeholder) 'Example' else 'Checked on *171#'];
    return parts.join(' · ');
  }
}

/// The type's name, or the script's own name for a type with more than one
/// script (Midnight bundle: Flexi and GH₵ 3).
String _title(AppState app, FlowScript s) {
  final t = TxnType.values.where((t) => app.flows.allFor(t).contains(s)).first;
  return app.flows.allFor(t).length > 1 ? s.name : t.label;
}

/// Page 8b: one flow script, step by step (read-only).
class FlowPage extends StatelessWidget {
  const FlowPage({super.key, required this.scriptId});
  final String scriptId;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    final script = app.flows.byId(scriptId);
    final lastRun = app.settings.flowLastRun(script.id);
    final updated = script.updated == null
        ? null
        : DateFormat('d MMM').format(DateTime.tryParse(script.updated!) ?? DateTime.now());

    Widget stepRow(int n, String when, String action, {bool pause = false}) => Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: pause ? kYellow : c.tint, shape: BoxShape.circle),
            child: Text(
              '$n',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: pause ? kOnYellow : c.accentText),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(when, style: TextStyle(fontSize: 14, color: c.muted)),
                const SizedBox(height: 1),
                Text(action, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('${_title(app, script)} flow', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Version ${script.version}${updated == null ? '' : ' · updated $updated'}',
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ),
                  if (lastRun != null)
                    lastRun == 'Last run OK'
                        ? Pill(lastRun, bg: c.okBg, fg: c.ok)
                        : Pill(lastRun, bg: c.errBg, fg: c.err),
                ],
              ),
              if (script.placeholder) ...[
                const SizedBox(height: 12),
                const InfoNote(
                  'Example menu texts and option numbers. Check them on a real *171# session before agents use this flow.',
                  icon: Icons.warning_amber_rounded,
                ),
              ],
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    stepRow(1, 'Start', 'Dial ${script.dial} on ${app.simLabel.split(' · ').first}'),
                    for (var i = 0; i < script.steps.length; i++) ...[
                      const Divider(),
                      stepRow(
                        i + 2,
                        script.steps[i].whenText,
                        script.steps[i].actionText,
                        pause: script.steps[i].pause,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'The app sends these replies in this order. Before each one it checks the screen is the expected one, so a number is never typed into the wrong menu. If it is not, the app stops. Flows are built into the app and change with app updates.',
                style: TextStyle(fontSize: 13, height: 1.45, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
