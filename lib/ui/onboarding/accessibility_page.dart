import 'package:material_ui/material_ui.dart';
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
              BigButton('Open Accessibility settings', onPressed: app.phone.openAccessibilitySettings),
              const SizedBox(height: 12),
              Text(
                'Come back when it is on. The app checks by itself.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.4, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
