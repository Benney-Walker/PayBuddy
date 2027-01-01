import 'package:flutter/material.dart';

/// Ben's pick (1 Jan): the new page slides in from the right over the old one,
/// which moves a little to the left. Back plays it the other way. 0.3s, so
/// agents serving customers aren't slowed down.
class SlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const SlidePageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final inside = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final under = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return SlideTransition(
      position: Tween(begin: Offset.zero, end: const Offset(-0.25, 0)).animate(under),
      child: SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(inside),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(-4, 0))],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// The same slide for pages that swap without a route: the setup steps.
/// [current] is the key of the page that is coming in.
Widget slideSwitch(Widget child, Animation<double> animation, Key? current) {
  final incoming = child.key == current;
  return SlideTransition(
    position:
        (incoming
                ? Tween(begin: const Offset(1, 0), end: Offset.zero)
                : Tween(begin: const Offset(-0.25, 0), end: Offset.zero))
            .animate(animation),
    child: child,
  );
}
