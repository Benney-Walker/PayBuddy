import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'ui/bundle_check.dart';
import 'ui/home/shell.dart';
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
        // Pages without an app bar get the same see-through bars.
        // The opening animation plays over whichever page comes first.
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: systemBarsStyle(Theme.of(context).brightness),
          child: OpeningIntro(child: child!),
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
    if (!app.welcomeSeen) return const WelcomePage();
    if (!app.showHome) return const SetupPage();
    if (app.needsLimits) return const LimitsSetupPage();
    return const PermissionWatcher(child: BundleCheckWatcher(child: HomeShell()));
  }
}
