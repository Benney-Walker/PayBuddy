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

    const steps = [
      'Tap Open Accessibility settings below',
      'Tap Installed apps (or Downloaded apps)',
      'Tap PayBuddy',
      'Switch it on, then tap Allow',
    ];

    Widget box(String head, String body, Color bg, Color fg) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              head,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg),
            ),
            const SizedBox(height: 6),
            Text(body, style: const TextStyle(fontSize: 13, height: 1.45)),
          ],
        ),
      ),
    );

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
                subtitle: 'This lets the app read the *171# pop-ups and type the menu choices for you.',
              ),
              const SizedBox(height: 18),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    box(
                      'It will',
                      'Read USSD pop-ups from the phone app. Type menu options, number and amount.',
                      c.okBg,
                      c.ok,
                    ),
                    const SizedBox(width: 10),
                    box('It will never', 'Type or save your PIN. Read other apps or your messages.', c.errBg, c.err),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // Google Play's prominent disclosure: what is read through the
              // Accessibility Service, how it is used, and that it stays on
              // the phone. Consent is the "I agree" button below.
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
                      'PayBuddy uses the Accessibility Service only while a transaction you started is running. '
                      'It reads the text of the *171# pop-ups, such as the customer name, number, amount, balance '
                      'and transaction ID, so it can answer the menus and save the result in your History.\n\n'
                      'This information is kept only on this phone. PayBuddy does not send it to us or to anyone '
                      'else. You can switch the service off at any time in your phone settings.',
                      style: TextStyle(fontSize: 13, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text('How to turn it on', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              for (var i = 0; i < steps.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: c.tint, shape: BoxShape.circle),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.accentText),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(steps[i], style: const TextStyle(fontSize: 15, height: 1.4))),
                    ],
                  ),
                ),
              const SizedBox(height: 28),
              Text(
                'Tap I agree to open Accessibility settings. Come back when it is on. The app checks by itself.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.4, color: c.muted),
              ),
              const SizedBox(height: 12),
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
