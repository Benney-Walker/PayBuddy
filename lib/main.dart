import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';

void main() {
  runApp(MaterialApp(
    title: 'PayBuddy',
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: const Scaffold(body: Center(child: Text('PayBuddy'))),
  ));
}
