import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../widgets.dart';
import 'accessibility_page.dart';
import 'sim_page.dart';

/// Page 1b: the setup checklist. The app stays here until all three are
/// done, and comes back here if one is turned off later.
class SetupPage extends StatelessWidget {
  const SetupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;

    Future<void> allowCalls() async {
      final ok = await app.requestCallPermission();
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Phone calls permission is off. Turn it on in the app settings.'),
            action: SnackBarAction(label: 'Open', onPressed: app.phone.openAppSettings),
          ),
        );
      }
    }

    void openSim() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SimPage()));
    void openAccessibility() =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccessibilityPage()));

    // The first step not done yet is highlighted and carries its button.
    final next = !app.accessibilityOn ? 0 : (!app.callPermission ? 1 : (!app.simChosen ? 2 : -1));

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${app.setupDone} of 3 done',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.accentText),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: app.setupDone / 3,
                  minHeight: 8,
                  backgroundColor: c.line,
                  color: kYellow,
                ),
              ),
              const SizedBox(height: 16),
              const PageTitle(
                'Set up in 3 steps',
                subtitle: 'The app needs these before it can run transactions for you.',
                size: 28,
              ),
              const SizedBox(height: 20),
              _SetupItem(
                icon: Icons.accessibility_new,
                title: 'Accessibility Service',
                text: 'Lets the app fill in the USSD menus.',
                done: app.accessibilityOn,
                current: next == 0,
                action: 'Turn on',
                onAction: openAccessibility,
              ),
              const SizedBox(height: 12),
              _SetupItem(
                icon: Icons.call_outlined,
                title: 'Phone calls permission',
                text: 'Needed to dial *171# from your agent SIM.',
                done: app.callPermission,
                current: next == 1,
                action: 'Allow',
                onAction: allowCalls,
              ),
              const SizedBox(height: 12),
              _SetupItem(
                icon: Icons.sim_card_outlined,
                title: 'Agent SIM',
                text: app.simChosen ? app.simLabel : 'Pick the SIM you use for agent work.',
                done: app.simChosen,
                current: next == 2,
                action: 'Choose',
                onAction: app.callPermission ? openSim : null,
                doneLabel: 'Change',
                onDoneTap: openSim,
              ),
              const SizedBox(height: 28),
              const InfoNote(
                'The app stays on this page until all 3 are done. If one is turned off later, you will be brought back here.',
              ),
              const SizedBox(height: 16),
              BigButton('Continue', onPressed: app.setupComplete ? app.confirmSetup : null),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetupItem extends StatelessWidget {
  const _SetupItem({
    required this.icon,
    required this.title,
    required this.text,
    required this.done,
    required this.current,
    required this.action,
    required this.onAction,
    this.doneLabel,
    this.onDoneTap,
  });

  final IconData icon;
  final String title;
  final String text;
  final bool done;
  final bool current;
  final String action;
  final VoidCallback? onAction;
  final String? doneLabel;
  final VoidCallback? onDoneTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final badge = IconBadge(
      icon: done ? Icons.check : icon,
      bg: done ? c.okBg : (current ? c.tint : c.line),
      fg: done ? c.ok : (current ? c.accentText : c.muted),
    );
    final words = Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(text, style: TextStyle(fontSize: 14, height: 1.4, color: c.muted)),
        ],
      ),
    );

    Widget trailing;
    if (done && doneLabel != null) {
      trailing = OutlinedButton(
        onPressed: onDoneTap,
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
        child: Text(doneLabel!),
      );
    } else if (done) {
      trailing = Text(
        'On',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.ok),
      );
    } else if (!current) {
      trailing = OutlinedButton(
        onPressed: onAction,
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
        child: Text(action),
      );
    } else {
      trailing = const SizedBox.shrink();
    }

    return SurfaceCard(
      border: Border.all(color: current ? kYellow : Colors.transparent, width: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              badge,
              const SizedBox(width: 14),
              words,
              if (!current) ...[const SizedBox(width: 8), trailing],
            ],
          ),
          if (current) ...[
            const SizedBox(height: 14),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              child: Text(action),
            ),
          ],
        ],
      ),
    );
  }
}
