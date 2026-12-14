import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'ui/home/shell.dart';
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
        title: 'PayBuddy',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: app.themeMode,
        home: const _Gate(),
      ),
    ),
  );
}

/// Welcome -> setup checklist -> Home. Goes back to the checklist whenever
/// a permission or the SIM is lost.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.welcomeSeen) return const WelcomePage();
    if (!app.showHome) return const SetupPage();
    return const HomeShell();
  }
}
