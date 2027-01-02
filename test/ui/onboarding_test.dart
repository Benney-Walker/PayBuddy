import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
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

    // Then both limits, before Home (Ben, 29 Dec). No guide.
    expect(find.text('Set your limits'), findsOneWidget);
    FilledButton cont2() => t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'));
    expect(cont2().onPressed, isNull);
    await t.enterText(find.byKey(const Key('setup-limit-airtime')), '100');
    await t.pump();
    expect(cont2().onPressed, isNull); // both are needed
    await t.enterText(find.byKey(const Key('setup-limit-money')), '20000');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    expect(app.settings.airtimeLimit, 10000);
    expect(app.settings.moneyLimit, 2000000);
    expect(find.text('Set your limits'), findsNothing);
    expect(find.text('How PayBuddy works'), findsNothing);
    expect(find.text('Money balance'), findsOneWidget); // Home
  });

  testWidgets('an agent updating from an older version sets the limits once before Home', (t) async {
    final prefs = {...readyPrefs}
      ..remove('limit_airtime')
      ..remove('limit_money');
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: prefs));
    await pumpApp(t, app!);
    expect(find.text('Set up in 3 steps'), findsNothing);
    expect(find.text('Set your limits'), findsOneWidget);
    await t.enterText(find.byKey(const Key('setup-limit-airtime')), '100');
    await t.enterText(find.byKey(const Key('setup-limit-money')), '0');
    await t.pump();
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue')).onPressed, isNull);
    await t.enterText(find.byKey(const Key('setup-limit-money')), '5000');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    expect(find.text('Money balance'), findsOneWidget);
  });

  testWidgets('limits are not required: Skip for now goes to Home and stays skipped (Ben, 30 Dec)', (t) async {
    final prefs = {...readyPrefs}
      ..remove('limit_airtime')
      ..remove('limit_money');
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: prefs));
    await pumpApp(t, app!);
    expect(find.text('Set your limits'), findsOneWidget);
    await tapOn(t, find.byKey(const Key('setup-limits-skip')));
    expect(find.text('Money balance'), findsOneWidget); // Home, usable
    expect(app.settings.limitsSkipped, isTrue);
    expect(app.limitsMissing, isTrue);
    expect(app.needsLimits, isFalse);
    expect(app.limitFor(TxnType.cashIn), isNull); // no limit, no warning
  });

  testWidgets('Home keeps reminding to set limits (option A): Later hides it for a day', (t) async {
    final now = DateTime(2026, 12, 30, 10);
    final prefs = {...readyPrefs, 'limits_skipped': true}
      ..remove('limit_airtime')
      ..remove('limit_money');
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: prefs, now: now));
    await pumpApp(t, app!);
    expect(find.byKey(const Key('limits-reminder')), findsOneWidget);
    expect(find.byKey(const Key('lock-reminder')), findsNothing); // one reminder at a time
    await tapOn(t, find.text('Later'));
    expect(find.byKey(const Key('limits-reminder')), findsNothing);
    expect(app.settings.limitsReminderSnoozedUntil, now.add(const Duration(days: 1)));

    // A day later it is back; Set now opens Limits.
    app.settings.limitsReminderSnoozedUntil = now.subtract(const Duration(minutes: 1));
    app.notifyListeners();
    await t.pumpAndSettle();
    await tapOn(t, find.text('Set now'));
    expect(find.text('Limits'), findsWidgets);
    await tapOn(t, find.byType(BackButton));

    // Both set: no more reminder.
    app.setAirtimeLimit(10000);
    app.setMoneyLimit(2000000);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('limits-reminder')), findsNothing);
    expect(app.showLimitsReminder, isFalse);
  });

  testWidgets('Settings has no guide pages: Help only replays the guide on Home (Ben, 2 Jan)', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    await tapOn(t, find.text('Settings'));
    expect(find.text('How PayBuddy works'), findsNothing);
    expect(find.text('Show the guide again'), findsOneWidget);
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
