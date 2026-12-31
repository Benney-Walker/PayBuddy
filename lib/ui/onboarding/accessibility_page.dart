import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../widgets.dart';

/// Page 1c: how to switch the Accessibility Service on. Closes by itself
/// once it is on.
class AccessibilityPage extends StatefulWidget {
  const AccessibilityPage({super.key});

  @override
  State<AccessibilityPage> createState() => _AccessibilityPageState();
}

class _AccessibilityPageState extends State<AccessibilityPage> {
  bool _closing = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    if (app.accessibilityOn && !_closing) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const StepHeader('Step 1 of 3'),
              const SizedBox(height: 18),
              const PageTitle(
                'Turn on the Accessibility Service',
                subtitle: 'PayBuddy uses it to fill in the MTN menus (*171#, *138#, *124#) for you.',
              ),
              const SizedBox(height: 18),
              // Google Play's prominent disclosure (kept short, Ben 29 Dec):
              // what is read, why, that it stays on the phone, and consent by
              // the "I agree" button below.
              Container(
                key: const Key('a11y-disclosure'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.line),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('What PayBuddy reads, and why', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    SizedBox(height: 6),
                    Text(
                      'Only while a transaction you started is running, it reads MTN\'s USSD pop-ups from *171#, *138# and *124# (customer name, '
                      'number, amount, balance, airtime left, transaction ID) to answer the menus and save the result.\n\n'
                      'It never types your PIN or reads other apps. Everything stays on this phone and is not sent '
                      'to anyone. You can turn it off any time.',
                      style: TextStyle(fontSize: 14, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'In settings, tap Installed apps, then PayBuddy, and switch it on.',
                style: TextStyle(fontSize: 14, height: 1.4, color: c.muted),
              ),
              const SizedBox(height: 28),
              BigButton('I agree, open settings', onPressed: app.phone.openAccessibilitySettings),
              const SizedBox(height: 8),
              // Not agreeing just goes back. Nothing is switched on, and the
              // setup list shows this step again.
              TextButton(
                key: const Key('a11y-not-now'),
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Not now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
