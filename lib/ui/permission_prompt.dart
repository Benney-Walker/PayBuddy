import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'onboarding/accessibility_page.dart';

/// Ben, 29 Dec: after setup, a missing permission is not a row in Settings
/// but a pop-up that takes the agent to the right place to turn it on.
/// Accessibility goes through [AccessibilityPage] first, so the agent always
/// sees Google Play's prominent disclosure before the phone's settings.
/// Returns once the pop-up is closed.
Future<void> showPermissionPrompt(BuildContext context) async {
  final app = context.read<AppState>();
  if (!app.missingPermission) return;
  final a11y = !app.accessibilityOn;
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('permission-prompt'),
      icon: Icon(a11y ? Icons.accessibility_new : Icons.call_outlined, color: ctx.c.accentText),
      title: Text(a11y ? 'Turn on the accessibility service' : 'Allow phone calls'),
      content: Text(
        a11y
            ? 'PayBuddy uses it to fill in the MTN menus for you. It is off, so transactions can\'t run until you turn it on.'
            : 'PayBuddy needs it to dial MTN codes like *171# on your agent SIM. It is off, so transactions can\'t run until you allow it.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Later')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
          child: Text(a11y ? 'Turn on' : 'Allow'),
        ),
      ],
    ),
  );
  if (go != true) {
    app.snoozePermissionPrompt();
    return;
  }
  if (!context.mounted) return;
  if (a11y) {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AccessibilityPage()));
  } else if (!await app.requestCallPermission()) {
    // Android stops asking after the agent says no twice: open the app's page.
    await app.phone.openAppSettings();
  }
}

/// Shows [showPermissionPrompt] over Home whenever a permission is missing,
/// at most once each time the app comes to the front ("Later" waits).
class PermissionWatcher extends StatefulWidget {
  const PermissionWatcher({super.key, required this.child});
  final Widget child;

  @override
  State<PermissionWatcher> createState() => _PermissionWatcherState();
}

class _PermissionWatcherState extends State<PermissionWatcher> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.missingPermission && !app.permissionPromptSnoozed && !_open) {
      _open = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted) await showPermissionPrompt(context);
        _open = false;
      });
    }
    return widget.child;
  }
}
