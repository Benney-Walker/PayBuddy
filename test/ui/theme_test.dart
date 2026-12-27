import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/theme/app_theme.dart';

void main() {
  Color? iconColor(Brightness b, Set<WidgetState> states) =>
      buildTheme(b).navigationBarTheme.iconTheme!.resolve(states)!.color;

  test('selected tab icon is dark on the pale pill, yellow in dark mode', () {
    expect(iconColor(Brightness.light, {WidgetState.selected}), kOnYellow);
    expect(iconColor(Brightness.dark, {WidgetState.selected}), kYellow);
    expect(iconColor(Brightness.light, {}), AppColors.light.text);
    expect(iconColor(Brightness.dark, {}), AppColors.dark.text);
  });

  test('system bars are see-through with icons that follow the theme', () {
    final light = systemBarsStyle(Brightness.light);
    expect(light.statusBarColor, Colors.transparent);
    expect(light.systemNavigationBarColor, Colors.transparent);
    expect(light.statusBarIconBrightness, Brightness.dark);
    expect(systemBarsStyle(Brightness.dark).systemNavigationBarIconBrightness, Brightness.light);
  });
}
