import 'package:flutter/material.dart';

import '../../core/rules.dart';
import '../../theme/app_theme.dart';

/// What the agent picked on the low balance warning.
enum LowBalanceChoice { check, sendAnyway }

/// Ben, 31 Dec: an amount above the balance is no longer blocked, because
/// the balance PayBuddy holds can be out of date. After Continue this card
/// slides in from the right at the top of the page and offers a balance
/// check, or going on. Null when the agent taps outside it or goes back.
Future<LowBalanceChoice?> showLowBalanceWarning(BuildContext context, {required int float}) {
  final still = MediaQuery.of(context).disableAnimations;
  return showGeneralDialog<LowBalanceChoice>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close the balance warning',
    barrierColor: Colors.transparent,
    transitionDuration: still ? Duration.zero : const Duration(milliseconds: 380),
    transitionBuilder: (_, animation, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(1.1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
      child: child,
    ),
    pageBuilder: (ctx, _, _) => SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: _Card(float: float),
        ),
      ),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.float});
  final int float;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Kept on one line.
    final amount = formatCedis(float).replaceAll(' ', '\u00A0');
    ButtonStyle style(Color bg, Color fg, [BorderSide? side]) => FilledButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      side: side,
      elevation: 0,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
    );
    Widget label(String s) => FittedBox(fit: BoxFit.scaleDown, child: Text(s, maxLines: 1));
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: 'Balance warning',
      child: Material(
        key: const Key('low-balance'),
        color: c.warnBg,
        elevation: 8,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Balance may be too low',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.warn),
              ),
              const SizedBox(height: 4),
              Text(
                'The last balance PayBuddy saw was $amount. Continue if you have enough balance.',
                style: TextStyle(fontSize: 14, height: 1.4, color: c.warn),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      key: const Key('low-balance-check'),
                      onPressed: () => Navigator.pop(context, LowBalanceChoice.check),
                      style: dark ? style(kYellow, kOnYellow) : style(kOnYellow, kYellow),
                      child: label('Check balance'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      key: const Key('low-balance-send'),
                      onPressed: () => Navigator.pop(context, LowBalanceChoice.sendAnyway),
                      style: style(Colors.transparent, c.warn, BorderSide(color: c.warn, width: 1.5)),
                      child: label('Send anyway'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
