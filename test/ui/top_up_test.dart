import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/state/app_state.dart';
import 'package:pay_buddy/ui/run/run_page.dart';

import 'fakes.dart';

void main() {
  final unset = {...readyPrefs}
    ..remove('own_number')
    ..remove('top_up_amount');
  final sheet = find.byKey(const Key('top-up-sheet'));
  const number = Key('top-up-number'), amount = Key('top-up-amount');

  Future<void> cancelRun(WidgetTester t) async {
    await t.runAsync(() async {
      await t.tap(find.text('Cancel'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
  }

  testWidgets('asks when the app opens; Later waits a day; Save ends it', (t) async {
    var now = DateTime(2027, 1, 1, 17);
    final app = (await t.runAsync(() => makeApp(readyPhone(), prefs: unset, now: now)))!;
    await pumpApp(t, app);
    await t.pumpAndSettle();
    expect(sheet, findsOneWidget);
    await t.tap(find.descendant(of: sheet, matching: find.text('Later')));
    await t.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(app.askTopUp, isFalse);
    expect(app.settings.topUpAskSnoozedUntil, now.add(const Duration(days: 1)));

    // The next day.
    app.settings.topUpAskSnoozedUntil = now.subtract(const Duration(minutes: 1));
    await t.runAsync(app.refresh);
    await t.pumpAndSettle();
    expect(sheet, findsOneWidget);
    // The phone knows the SIM's number; the amount is the agent's.
    expect(t.widget<TextField>(find.byKey(number)).controller!.text, '024 111 4521');
    await t.enterText(find.byKey(amount), '20');
    await t.pump();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(sheet, findsNothing);
    expect((app.ownNumber, app.topUpAmount, app.askTopUp), ('0241114521', 2000, false));
  });

  testWidgets('Top up airtime without them asks first, then runs', (t) async {
    final phone = readyPhone()..sims = const [SimCard(slot: 0, carrier: 'MTN')];
    final app = (await t.runAsync(() => makeApp(phone, prefs: unset)))!;
    app.snoozeTopUpAsk();
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-top-up')));
    expect(sheet, findsOneWidget);
    FilledButton save() => t.widget(find.widgetWithText(FilledButton, 'Save and top up'));
    await t.enterText(find.byKey(amount), '15');
    await t.pump();
    expect(save().onPressed, isNull); // no number yet
    await t.enterText(find.byKey(number), '0551112223');
    await t.pump();
    await t.tap(find.text('Save and top up'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(RunPage), findsOneWidget);
    expect(phone.lastDriver!.dialled, '*171*22*15*0551112223#');
    await cancelRun(t);
  });

  testWidgets('saved: one tap dials, and success adds to the airtime balance', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(
      () => makeApp(phone, prefs: {...readyPrefs, 'airtime_left': 210, 'airtime_left_at': 1000}),
    ))!;
    await pumpApp(t, app);
    await t.tap(find.byKey(const Key('home-top-up')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(sheet, findsNothing);
    final d = phone.lastDriver!;
    expect(d.dialled, '*171*22*20*0241114521#');
    await t.runAsync(() async {
      d.show('Send GHS 20 Airtime to 233241114521. Fee is GHS 0.00. Enter MM PIN or 2 to cancel.');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      d.show(
        'Airtime payment made for GHS 20.00 to 233241114521. TransactionID: 96359700231. MTN Re-charge',
        input: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(app.airtimeLeft, 2210);
    expect(app.float, 423000);
  });

  testWidgets('a top up above the money balance warns first', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: {...readyPrefs, 'float': 1000})))!;
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-top-up')));
    expect(find.byType(RunPage), findsNothing);
    expect(phone.lastDriver, isNull);
  });

  testWidgets('can be changed in Settings; another SIM needs its own number', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.text('Settings'));
    expect(find.text('024 111 4521 · ₵20'), findsOneWidget);
    await tapOn(t, find.text('Airtime top up'));
    await t.enterText(find.byKey(amount), '50');
    await t.pump();
    await tapOn(t, find.text('Save'));
    expect(app.topUpAmount, 5000);
    expect(phone.authAsked, 1); // a change asks for the fingerprint first
    expect(find.text('024 111 4521 · ₵50'), findsOneWidget);
    app.chooseSim(app.sims.last);
    expect((app.ownNumber, app.topUpAmount), (null, 5000));
    // The new SIM's number is a change too: the amount was saved before.
    expect(await t.runAsync(() => app.setTopUp('0241230000', 5000)), TopUpSave.saved);
    expect(phone.authAsked, 2);
  });

  testWidgets('the first save asks nothing; saving the same values asks nothing', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: unset)))!;
    expect(await t.runAsync(() => app.setTopUp('024 111 4521', 2000)), TopUpSave.saved);
    expect(await t.runAsync(() => app.setTopUp('0241114521', 2000)), TopUpSave.saved);
    expect(phone.authAsked, 0);
  });

  testWidgets('a change that fails the fingerprint keeps the old number and amount', (t) async {
    final phone = readyPhone()..passAuth = false;
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.text('Settings'));
    await tapOn(t, find.text('Airtime top up'));
    await t.enterText(find.byKey(number), '0559998888');
    await t.enterText(find.byKey(amount), '100');
    await t.pump();
    await tapOn(t, find.text('Save'));
    expect(phone.authAsked, 1);
    expect((app.ownNumber, app.topUpAmount), ('0241114521', 2000));
    expect(find.textContaining('Not changed.'), findsOneWidget);
    expect(find.byKey(amount), findsOneWidget); // still on the page, nothing saved
  });

  testWidgets('with no screen lock a change is refused and explained', (t) async {
    final phone = readyPhone()..secure = false;
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.text('Settings'));
    await tapOn(t, find.text('Airtime top up'));
    await t.enterText(find.byKey(amount), '100');
    await t.pump();
    await tapOn(t, find.text('Save'));
    expect(find.text('Set a screen lock first'), findsOneWidget);
    expect(phone.authAsked, 0);
    expect(app.topUpAmount, 2000);
    await tapOn(t, find.text('Not now'));
    expect(find.text('Set a screen lock first'), findsNothing);
  });
}
