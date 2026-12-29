import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

import 'fakes.dart';

void main() {
  testWidgets('welcome, then setup checklist until all 3 are done', (t) async {
    final phone = FakePhone();
    final app = await t.runAsync(() => makeApp(phone));
    await pumpApp(t, app!);

    expect(find.text('Faster Momo transactions, fewer mistakes'), findsOneWidget);
    expect(find.textContaining('Not made by or affiliated with MTN'), findsOneWidget);
    await tapOn(t, find.text('Get started'));

    expect(find.text('Set up in 3 steps'), findsOneWidget);
    expect(find.text('0 of 3 done'), findsOneWidget);
    FilledButton cont() => t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'));
    expect(cont().onPressed, isNull);

    // The agent switches the service on in Android settings and comes back.
    phone.accessibility = true;
    await t.runAsync(app.checkPhone);
    await t.pump();
    expect(find.text('1 of 3 done'), findsOneWidget);

    await t.runAsync(() async {
      await t.ensureVisible(find.widgetWithText(FilledButton, 'Allow'));
      await t.tap(find.widgetWithText(FilledButton, 'Allow'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pump();
    expect(find.text('2 of 3 done'), findsOneWidget);

    await tapOn(t, find.widgetWithText(FilledButton, 'Choose'));
    expect(find.text('Choose your agent SIM'), findsOneWidget);
    expect(find.text('Can use'), findsOneWidget);
    expect(find.text('Not MTN'), findsOneWidget);
    await tapOn(t, find.text('Use SIM 1'));

    expect(find.text('3 of 3 done'), findsOneWidget);
    expect(cont().onPressed, isNotNull);
    await tapOn(t, find.text('Continue'));
    expect(find.text('Set up in 3 steps'), findsNothing);

    // Then the short guide, once: Next through it, or Skip.
    expect(find.text('How PayBuddy works'), findsOneWidget);
    expect(find.text('1. Type the number and amount'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tapOn(t, find.text('Next'));
    }
    expect(find.text('5. Keep your balance right'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    await tapOn(t, find.text('Start using PayBuddy'));
    expect(find.text('How PayBuddy works'), findsNothing);
    expect(app.settings.guideSeen, isTrue);
  });

  testWidgets('Skip ends the guide; Settings > Help opens it again', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: {...readyPrefs, 'guide_seen': false}));
    await pumpApp(t, app!);
    expect(find.text('How PayBuddy works'), findsOneWidget);
    await tapOn(t, find.text('Skip'));
    expect(find.text('How PayBuddy works'), findsNothing);
    await tapOn(t, find.text('Settings'));
    await t.ensureVisible(find.text('How PayBuddy works'));
    await tapOn(t, find.text('How PayBuddy works'));
    expect(find.text('1. Type the number and amount'), findsOneWidget);
    await tapOn(t, find.text('Skip'));
    expect(find.text('Help'), findsOneWidget);
  });

  testWidgets('a permission turned off later brings a pop-up over Home, not the checklist', (t) async {
    final phone = readyPhone();
    final app = await t.runAsync(() => makeApp(phone, prefs: readyPrefs));
    await pumpApp(t, app!);
    expect(find.byKey(const Key('permission-prompt')), findsNothing);

    phone.accessibility = false;
    await t.runAsync(app.checkPhone);
    await t.pumpAndSettle();
    expect(find.text('Set up in 3 steps'), findsNothing);
    expect(find.text('Turn on the accessibility service'), findsOneWidget);

    // Later: it waits until the app comes back to the front.
    await tapOn(t, find.descendant(of: find.byKey(const Key('permission-prompt')), matching: find.text('Later')));
    expect(find.byKey(const Key('permission-prompt')), findsNothing);
    expect(find.text('Agent SIM'), findsNothing); // still on Home

    // Turn on: the disclosure page comes first (Google Play rule).
    app.permissionPromptSnoozed = false;
    app.notifyListeners();
    await t.pumpAndSettle();
    await tapOn(t, find.descendant(of: find.byKey(const Key('permission-prompt')), matching: find.text('Turn on')));
    expect(find.text('I agree, open settings'), findsOneWidget);
  });

  testWidgets('a transaction with phone calls off asks to allow it instead of starting', (t) async {
    final phone = readyPhone();
    final app = await t.runAsync(() => makeApp(phone, prefs: readyPrefs));
    await pumpApp(t, app!);
    phone.calls = false;
    phone.grantOnRequest = true;
    await t.runAsync(app.checkPhone);
    await t.pumpAndSettle();
    expect(find.text('Allow phone calls'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.descendant(of: find.byKey(const Key('permission-prompt')), matching: find.text('Allow')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(app.callPermission, isTrue);
    expect(find.byKey(const Key('permission-prompt')), findsNothing);
  });
}
