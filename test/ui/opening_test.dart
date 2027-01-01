import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/ui/opening_intro.dart';

import 'fakes.dart';

/// The opening animation draws over the page while it plays.
bool introShowing() => find
    .byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_IntroPainter')
    .evaluate()
    .isNotEmpty;

void main() {
  testWidgets('opening animation: the splash screen glides into the Home balance card (Ben, 31 Dec)', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    expect(introShowing(), isTrue);
    expect(balanceCardKey.currentContext, isNotNull); // it has a card to land on

    // The icon holds for 0.4s, then glides for about 1.25s: landing on the card
    // takes longer than the plain fade used before setup.
    await t.pump(const Duration(milliseconds: 1400));
    await t.pump();
    expect(introShowing(), isTrue);
    await t.pump(const Duration(milliseconds: 300));
    await t.pump();
    expect(introShowing(), isFalse);

    await t.pumpAndSettle();
    expect(introShowing(), isFalse);
    expect(find.text('Current balance'), findsOneWidget);
  });

  testWidgets('opening animation before setup: no card yet, so the icon fades and the page comes in', (t) async {
    final app = await t.runAsync(() => makeApp(FakePhone()));
    await pumpApp(t, app!);
    expect(introShowing(), isTrue);
    expect(balanceCardKey.currentContext, isNull);

    // 0.4s still, then about 0.8s of movement (Ben, 1 Jan: slower).
    await t.pump(const Duration(milliseconds: 1100));
    expect(introShowing(), isTrue);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(introShowing(), isFalse);
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('opening animation is skipped when the phone has animations turned off', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    expect(introShowing(), isFalse);
  });
}
