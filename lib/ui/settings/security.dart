import 'package:flutter/material.dart';

import '../../state/app_state.dart';

/// Turns the history lock on, or explains what's missing. Shared by
/// Settings > Security and the Home reminder.
Future<void> turnOnHistoryLock(BuildContext context, AppState app) async {
  if (!await app.phone.isDeviceSecure()) {
    if (!context.mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set a screen lock first'),
        content: const Text(
          'PayBuddy uses your phone\'s own fingerprint or PIN. This phone has no screen lock yet. '
          'Set one in the phone\'s settings, then come back and turn this on.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Open settings')),
        ],
      ),
    );
    if (open == true) await app.phone.openSecuritySettings();
    return;
  }
  final ok = await app.setHistoryLock(true);
  if (ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('History is protected')));
  }
}

/// Settings > Security > Protect history.
Future<void> editHistoryLock(BuildContext context, AppState app) async {
  final on = app.historyLock;
  final change = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Protect history'),
      content: Text(
        on
            ? 'Deleting or exporting history asks for your fingerprint or phone PIN. Turn this off?'
            : 'Ask for your fingerprint or phone PIN before anyone deletes or exports your transaction history.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(on ? 'Turn off' : 'Turn on')),
      ],
    ),
  );
  if (change != true || !context.mounted) return;
  if (on) {
    await app.setHistoryLock(false);
  } else {
    await turnOnHistoryLock(context, app);
  }
}
