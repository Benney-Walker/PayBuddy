import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../core/rules.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'widgets.dart';

/// Ben, 29 Dec: after a data bundle request the app goes back to normal, and
/// keeps asking the agent whether MTN's Mobile Money prompt went through
/// until they answer. A yes takes the amount off the float.
class BundleCheckWatcher extends StatefulWidget {
  const BundleCheckWatcher({super.key, required this.child});
  final Widget child;

  @override
  State<BundleCheckWatcher> createState() => _BundleCheckWatcherState();
}

class _BundleCheckWatcherState extends State<BundleCheckWatcher> {
  bool _open = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // The question is due by the clock, not only when something changes.
    _tick = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final r = app.missingPermission ? null : app.bundleToAsk;
    if (r != null && !_open) {
      _open = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted) await askBundle(context, r);
        _open = false;
      });
    }
    return widget.child;
  }
}

/// Asks about one data bundle. "Not yet" asks again later.
Future<void> askBundle(BuildContext context, TxnRecord r) async {
  final app = context.read<AppState>();
  final answer = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      key: const Key('bundle-check'),
      icon: Icon(Icons.swap_vert, color: ctx.c.accentText),
      title: Text('Did the ${r.type.label.toLowerCase()} go through?'),
      content: Text(
        '${r.amount == null ? r.type.label : formatCedis(r.amount!)} for ${formatNumber(r.number)} at '
        '${timeOf(r.createdAt)}. Check for the ${r.type.paidByAirtime ? 'MTN' : 'Mobile Money'} SMS before you answer.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Not yet')),
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('It failed')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
          child: const Text('It went through'),
        ),
      ],
    ),
  );
  if (answer == null) {
    app.snoozeBundleAsk();
  } else {
    await app.settle(r, wentThrough: answer);
  }
}
