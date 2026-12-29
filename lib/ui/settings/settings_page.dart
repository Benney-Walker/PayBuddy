import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../onboarding/accessibility_page.dart';
import '../onboarding/guide_page.dart';
import '../onboarding/sim_page.dart';
import 'export_sheet.dart';
import 'flow_pages.dart';
import 'limits_page.dart';
import 'security.dart';

/// Page 8: Settings. No app lock; history can be protected (Security).
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;

    void push(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    void sheet(Widget s) => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => s);

    Widget section(String title, List<_Item> items) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              title,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.accentText),
            ),
          ),
          Material(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[if (i > 0) const Divider(), items[i]],
              ],
            ),
          ),
        ],
      ),
    );

    final flowCount = TxnType.values.length;
    final themeLabel = switch (app.themeMode) {
      ThemeMode.system => 'Phone setting',
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
    };

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(
              height: 44,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Settings', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 12),
            section('Phone', [
              _Item('Agent SIM', app.simLabel, onTap: () => push(const SimPage(fromSettings: true))),
              _Item(
                'Accessibility Service',
                app.accessibilityOn ? 'On' : 'Off',
                ok: app.accessibilityOn,
                onTap: () =>
                    app.accessibilityOn ? app.phone.openAccessibilitySettings() : push(const AccessibilityPage()),
              ),
              _Item(
                'Phone calls permission',
                app.callPermission ? 'On' : 'Off',
                ok: app.callPermission,
                onTap: app.phone.openAppSettings,
              ),
            ]),
            section('Transactions', [
              _Item('Flow scripts', '$flowCount flows', onTap: () => push(const FlowListPage())),
              _Item(
                'Wait for network',
                '${app.settings.stepTimeoutSeconds} s',
                onTap: () => _pickTimeout(context, app),
              ),
              _Item('MTN prefixes', '${app.mtnPrefixes.length}', onTap: () => _editPrefixes(context, app)),
              _Item('Limits', _limitsSummary(app), onTap: () => push(const LimitsPage())),
            ]),
            section('Data', [
              _Item(
                'Export to CSV',
                '',
                onTap: () async {
                  if (await app.unlockHistory('Export history')) sheet(const ExportSheet());
                },
              ),
              _Item('Delete all history', '', danger: true, onTap: () => _confirmDelete(context, app)),
            ]),
            section('Security', [
              _Item(
                'Protect history',
                app.historyLock ? 'On' : 'Off',
                ok: app.historyLock,
                onTap: () => editHistoryLock(context, app),
              ),
            ]),
            section('Look', [_Item('Theme', themeLabel, onTap: () => _pickTheme(context, app))]),
            section('Help', [
              _Item(
                'How PayBuddy works',
                '',
                onTap: () => push(Builder(builder: (ctx) => GuidePage(onDone: () => Navigator.of(ctx).pop()))),
              ),
            ]),
            const SizedBox(height: 4),
            Text(
              app.version.isEmpty
                  ? 'PayBuddy · Powered by Bynex Labs'
                  : 'PayBuddy ${app.version} · Powered by Bynex Labs',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.4, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _pickTimeout(BuildContext context, AppState app) async {
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Wait for network'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'How long to wait for each USSD menu before stopping.',
              style: TextStyle(fontSize: 14, color: ctx.c.muted),
            ),
          ),
          RadioGroup<int>(
            groupValue: app.settings.stepTimeoutSeconds,
            onChanged: (v) => Navigator.pop(ctx, v),
            child: Column(
              children: [
                for (final s in const [20, 30, 45, 60])
                  RadioListTile<int>(value: s, title: Text('$s seconds${s == 30 ? ' (default)' : ''}')),
              ],
            ),
          ),
        ],
      ),
    );
    if (v != null) app.setStepTimeout(v);
  }

  static String _limitsSummary(AppState app) {
    final n = [app.settings.airtimeLimit, app.settings.moneyLimit].where((l) => l != null).length;
    return n == 0 ? 'Off' : '$n on';
  }

  static Future<void> _pickTheme(BuildContext context, AppState app) async {
    final v = await showDialog<ThemeMode>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Theme'),
        children: [
          RadioGroup<ThemeMode>(
            groupValue: app.themeMode,
            onChanged: (v) => Navigator.pop(ctx, v),
            child: const Column(
              children: [
                RadioListTile(value: ThemeMode.system, title: Text('Phone setting')),
                RadioListTile(value: ThemeMode.light, title: Text('Light')),
                RadioListTile(value: ThemeMode.dark, title: Text('Dark')),
              ],
            ),
          ),
        ],
      ),
    );
    if (v != null) app.setThemeMode(v);
  }

  static Future<void> _editPrefixes(BuildContext context, AppState app) async {
    final ctl = TextEditingController(text: app.mtnPrefixes.join(', '));
    String? error;
    final v = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('MTN prefixes'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Numbers starting with these get a tick on the form. Other numbers only get a warning.',
                style: TextStyle(fontSize: 14, color: ctx.c.muted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(errorText: error, hintText: '024, 025, 053'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => ctl.text = kDefaultMtnPrefixes.join(', '), child: const Text('Reset')),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final list = ctl.text.split(RegExp(r'[,\s]+')).where((s) => s.isNotEmpty).toSet().toList();
                if (list.isEmpty || list.any((p) => !RegExp(r'^0\d\d$').hasMatch(p))) {
                  setState(() => error = 'Use 3-digit prefixes like 024, separated by commas.');
                  return;
                }
                Navigator.pop(ctx, list..sort());
              },
              style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (v != null) app.setMtnPrefixes(v);
  }

  static Future<void> _confirmDelete(BuildContext context, AppState app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all history?'),
        content: const Text(
          'Every saved transaction on this phone will be deleted. This cannot be undone. Export to CSV first if you need a copy.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: ctx.c.err,
              foregroundColor: Colors.white,
              minimumSize: const Size(80, 44),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && await app.unlockHistory('Delete all history')) {
      await app.deleteHistory();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('History deleted')));
      }
    }
  }
}

class _Item extends StatelessWidget {
  const _Item(this.k, this.v, {required this.onTap, this.ok = false, this.danger = false});
  final String k;
  final String v;
  final VoidCallback onTap;
  final bool ok;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                k,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: danger ? c.err : c.text),
              ),
            ),
            if (v.isNotEmpty)
              Flexible(
                child: Text(
                  v,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ok ? c.ok : c.muted),
                ),
              ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 20, color: c.muted),
          ],
        ),
      ),
    );
  }
}
