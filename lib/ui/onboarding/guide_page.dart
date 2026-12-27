import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../widgets.dart';

/// One card of the guide: a big icon, a short title, one or two lines.
class _Tip {
  const _Tip(this.icon, this.title, this.text);
  final IconData icon;
  final String title;
  final String text;
}

const _tips = [
  _Tip(
    Icons.edit_note,
    'Type the number and amount',
    'Pick Cash-in, Cash-out, Airtime or To agent. Enter the number and amount, then tap Continue.',
  ),
  _Tip(
    Icons.do_not_touch_outlined,
    "Don't touch the screen",
    'PayBuddy dials *171# and answers the menus for you. It takes a few seconds.',
  ),
  _Tip(
    Icons.person_search_outlined,
    'Check the name, then type your PIN',
    'PayBuddy stops and shows the customer\'s name. If it\'s right, type your PIN in the pop-up. '
        'If not, tap Cancel. No money moves. PayBuddy never sees your PIN.',
  ),
  _Tip(
    Icons.fact_check_outlined,
    'See the result',
    'Every transaction is saved in History. If it says Needs check, look at your SMS, '
        'then tap It went through or It failed.',
  ),
  _Tip(
    Icons.account_balance_wallet_outlined,
    'Keep your balance right',
    'Tap Check on Home after you load e-cash or receive e-cash from another agent. '
        'PayBuddy reads your balance and updates it on Home.',
  ),
];

/// A short swipe guide: shown once after setup, and again from Settings.
class GuidePage extends StatefulWidget {
  const GuidePage({super.key, required this.onDone});

  /// Called by Skip and by the last card's button.
  final VoidCallback onDone;

  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  final _pages = PageController();
  int _i = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final last = _i == _tips.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'How PayBuddy works',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.accentText),
                  ),
                  const Spacer(),
                  if (!last) TextButton(onPressed: widget.onDone, child: const Text('Skip')),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _tips.length,
                  onPageChanged: (i) => setState(() => _i = i),
                  itemBuilder: (_, i) {
                    final t = _tips[i];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 112,
                          height: 112,
                          decoration: const BoxDecoration(color: kYellow, shape: BoxShape.circle),
                          child: Icon(t.icon, size: 56, color: kOnYellow),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          '${i + 1}. ${t.title}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 24, height: 1.25, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          t.text,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16, height: 1.5, color: c.muted),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var d = 0; d < _tips.length; d++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: d == _i ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: d == _i ? kYellow : c.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              BigButton(
                last ? 'Start using PayBuddy' : 'Next',
                onPressed: last
                    ? widget.onDone
                    : () => _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
