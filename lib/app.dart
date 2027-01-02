import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'theme/page_transitions.dart';
import 'ui/bundle_check.dart';
import 'ui/guide/guide.dart';
import 'ui/home/shell.dart';
import 'ui/morning_check.dart';
import 'ui/opening_intro.dart';
import 'ui/permission_prompt.dart';
import 'ui/onboarding/limits_setup_page.dart';
import 'ui/onboarding/setup_page.dart';
import 'ui/onboarding/welcome_page.dart';

class PayBuddyApp extends StatelessWidget {
  const PayBuddyApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: state,
    child: Consumer<AppState>(
      builder: (context, app, _) => MaterialApp(
        title: 'Pay Buddy',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: app.themeMode,
        navigatorKey: guideNavigatorKey,
        navigatorObservers: [appRoutes],
        // Pages without an app bar get the same see-through bars.
        // The opening animation plays over whichever page comes first.
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: systemBarsStyle(Theme.of(context).brightness),
          child: OpeningIntro(child: GuideLayer(child: child!)),
        ),
        home: const _Gate(),
      ),
    ),
  );
}

/// Welcome -> setup checklist -> limits -> Home. Goes back to the checklist whenever
/// a permission or the SIM is lost.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final Widget page;
    if (!app.welcomeSeen) {
      page = const WelcomePage(key: ValueKey('welcome'));
    } else if (!app.showHome) {
      page = const SetupPage(key: ValueKey('setup'));
    } else if (app.needsLimits) {
      page = const LimitsSetupPage(key: ValueKey('limits'));
    } else {
      page = const PermissionWatcher(
        key: ValueKey('home'),
        child: BundleCheckWatcher(child: HomeShell()),
      );
    }
    // Each step slides in from the right, like the other pages (Ben, 1 Jan).
    final still = MediaQuery.of(context).disableAnimations;
    return AnimatedSwitcher(
      duration: still ? Duration.zero : const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => slideSwitch(child, animation, page.key),
      child: page,
    );
  }
}
