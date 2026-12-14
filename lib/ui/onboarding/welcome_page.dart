import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../widgets.dart';

/// Page 1a: first screen after install.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget point(IconData icon, String title, String text) => SurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon: icon, bg: c.tint, fg: c.accentText),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(text, style: TextStyle(fontSize: 14, height: 1.45, color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 28),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 68),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        BrandMark(),
                        SizedBox(width: 12),
                        Text('PayBuddy', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'Faster Momo transactions, fewer mistakes',
                      style: TextStyle(fontSize: 30, height: 1.2, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Type the number and amount. The app dials and goes through the menus for you.',
                      style: TextStyle(fontSize: 16, height: 1.5, color: c.muted),
                    ),
                    const SizedBox(height: 28),
                    point(
                      Icons.touch_app_outlined,
                      'No more menu typing',
                      'Cash-in, cash-out and balance check in a few taps.',
                    ),
                    const SizedBox(height: 14),
                    point(
                      Icons.lock_outline,
                      'Your PIN stays yours',
                      'The app stops at the name screen. You check the name and type the PIN yourself.',
                    ),
                    const SizedBox(height: 14),
                    point(
                      Icons.receipt_long_outlined,
                      'Every transaction recorded',
                      'Transaction ID, amount and new balance saved on this phone.',
                    ),
                    const Spacer(),
                    const SizedBox(height: 28),
                    BigButton('Get started', onPressed: () => context.read<AppState>().markWelcomeSeen()),
                    const SizedBox(height: 14),
                    Text(
                      kFooter,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, height: 1.4, color: c.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
