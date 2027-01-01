import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// Ben, 1 Jan: pages slide in from the right (0.3s) and Back slides them away;
/// bottom tabs and setup steps slide too.
void main() {
  testWidgets('a page slides in from the right and Back slides it away', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    await t.pumpAndSettle();
    final width = t.view.physicalSize.width / t.view.devicePixelRatio;

    await t.tap(find.byKey(const Key('home-cashin')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final mid = t.getTopLeft(find.text('New transaction')).dx;
    expect(mid, greaterThan(40)); // still on its way in from the right
    expect(mid, lessThan(width));
    await t.pumpAndSettle();
    final settled = t.getTopLeft(find.text('New transaction')).dx;
    expect(settled, lessThan(mid));

    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(t.getTopLeft(find.text('New transaction')).dx, greaterThan(settled)); // moving back to the right
    await t.pumpAndSettle();
    expect(find.text('New transaction'), findsNothing);
  });

  testWidgets('a bottom tab slides in from its side', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    await t.pumpAndSettle();
    final still = t.getTopLeft(find.byType(IndexedStack)).dx;

    await t.tap(find.text('Reports'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(t.getTopLeft(find.byType(IndexedStack)).dx, greaterThan(still)); // comes from the right
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byType(IndexedStack)).dx, still);

    await t.tap(find.text('Home'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(t.getTopLeft(find.byType(IndexedStack)).dx, lessThan(still)); // comes from the left
    await t.pumpAndSettle();
  });

  testWidgets('setup step change is animated', (t) async {
    final app = await t.runAsync(() => makeApp(FakePhone()));
    await pumpApp(t, app!);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Get started'));
    await t.pumpAndSettle();
    await t.tap(find.text('Get started'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // Both steps are on screen while the new one slides over the old one.
    expect(find.text('Get started'), findsOneWidget);
    expect(t.getTopLeft(find.text('Set up in 3 steps')).dx, greaterThan(40));
    await t.pumpAndSettle();
    expect(find.text('Get started'), findsNothing);
  });
}
