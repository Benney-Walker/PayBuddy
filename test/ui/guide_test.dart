import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/ui/form/txn_form_page.dart';
import 'package:pay_buddy/ui/run/run_page.dart';

import 'fakes.dart';

Future<void> screen(WidgetTester t, FakeUssd d, String text) async {
  d.show(text);
  await t.pump();
  await t.pump();
}

void main() {
  final card = find.byKey(const Key('guide-card'));
  Finder inCard(String text) => find.descendant(of: card, matching: find.text(text));
  final now = DateTime(2027, 1, 8, 7, 50);

  Future<dynamic> open(WidgetTester t, {int? step, Map<String, Object>? prefs, FakePhone? phone}) async {
    final app = (await t.runAsync(
      () => makeApp(phone ?? readyPhone(), now: now, prefs: {...(prefs ?? readyPrefs), 'guide_step': ?step}),
    ))!;
    await pumpApp(t, app);
    await t.pumpAndSettle();
    return app;
  }

  testWidgets('a new agent gets the guide after setup; an agent from an older version does not', (t) async {
    final fresh = (await t.runAsync(() => makeApp(readyPhone(), prefs: {'welcome_seen': true, 'sim_slot': 0})))!;
    expect(fresh.guideStep, 0);
    fresh.confirmSetup();
    expect(fresh.guideStep, 1);
    final older = (await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs)))!;
    expect(older.guideStep, 0);
    expect(older.guideOn, isFalse);
  });

  testWidgets('step 1 lights Check: the rest of Home is held still, and Check really runs', (t) async {
    final phone = readyPhone();
    final app = await open(t, step: 1, phone: phone);
    expect(inCard('Check your money balance'), findsOneWidget);
    expect(inCard('Step 1 of 12'), findsOneWidget);
    expect(find.byKey(const Key('guide-next')), findsNothing); // the agent has to tap Check
    await t.tap(find.byKey(const Key('home-more')), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.text('Paid by MoMo'), findsNothing);
    await t.tap(find.byKey(const Key('home-balance')));
    await t.pumpAndSettle();
    expect(find.byType(RunPage), findsOneWidget);
    expect(phone.lastDriver!.dialled, '*171#');
    expect(app.guideStep, 2);
    expect(card, findsNothing); // not over the running check
    await t.pump(const Duration(seconds: 40)); // the check times out: no timers left
    await t.pumpAndSettle();
  });

  testWidgets('step 2 after a check that did not finish offers Try again', (t) async {
    final app = await open(t, step: 2);
    expect(inCard("That didn't finish"), findsOneWidget);
    await t.tap(find.byKey(const Key('guide-again')));
    await t.pumpAndSettle();
    expect(app.guideStep, 1);
    app.settings.moneyCheckedAt = now;
    app.guideGo(2);
    await t.pumpAndSettle();
    expect(inCard('Your balance is up to date'), findsOneWidget);
    await t.tap(find.byKey(const Key('guide-next')));
    await t.pumpAndSettle();
    expect(inCard('Check your airtime'), findsOneWidget);
  });

  testWidgets('cash-in is practice: the form never dials, and Next goes back to Home', (t) async {
    final phone = readyPhone();
    final app = await open(t, step: 5, phone: phone);
    expect(inCard('Cash-in'), findsOneWidget);
    await t.tap(find.byKey(const Key('home-cashin')));
    await t.pumpAndSettle();
    expect(find.byType(TxnFormPage), findsOneWidget);
    expect(find.text('Practice: nothing is sent'), findsOneWidget);
    expect(inCard('Step 6 of 12 · Practice'), findsOneWidget);
    // The lit field can be used.
    await t.tap(find.byKey(const Key('number')));
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.tap(find.byKey(const Key('guide-next')));
    await t.pumpAndSettle();
    expect(inCard('Amount'), findsOneWidget);
    await t.enterText(find.byKey(const Key('amount')), '200');
    await t.tap(find.byKey(const Key('guide-next')));
    await t.pumpAndSettle();
    expect(inCard('Continue'), findsOneWidget);
    await t.tap(find.byKey(const Key('guide-next')));
    await t.pumpAndSettle();
    expect(find.byType(TxnFormPage), findsNothing);
    expect(app.guideStep, 9);
    expect(inCard('Cash-out and To agent'), findsOneWidget);
    expect(phone.lastDriver, isNull);
    expect(await t.runAsync(() => app.repo.list()), isEmpty);
  });

  testWidgets('More: paid by MoMo or airtime, Add, then You are ready', (t) async {
    final app = await open(t, step: 10);
    expect(inCard('Airtime and More'), findsOneWidget);
    await t.tap(find.byKey(const Key('home-more')));
    await t.pumpAndSettle();
    expect(inCard('Paid by MoMo or by airtime'), findsOneWidget);
    await t.tap(find.byKey(const Key('guide-next')));
    await t.pumpAndSettle();
    expect(inCard('Add what you use'), findsOneWidget);
    await t.tap(find.byKey(const Key('guide-next')));
    await t.pumpAndSettle();
    expect(inCard("You're ready"), findsOneWidget);
    expect(find.byKey(const Key('guide-skip')), findsNothing);
    await t.tap(find.byKey(const Key('guide-next')));
    await t.pumpAndSettle();
    expect(card, findsNothing);
    expect(app.guideStep, 0);
    expect(app.settings.guideDoneAt, now);
  });

  testWidgets('Skip asks first; Settings plays it again from step 1', (t) async {
    final app = await open(t, step: 3);
    await t.tap(find.byKey(const Key('guide-skip')));
    await t.pumpAndSettle();
    expect(find.text('Skip the guide?'), findsOneWidget);
    await t.tap(find.text('Keep going'));
    await t.pumpAndSettle();
    expect(app.guideStep, 3);
    await t.tap(find.byKey(const Key('guide-skip')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('guide-skip-yes')));
    await t.pumpAndSettle();
    expect(app.guideStep, 0);
    expect(card, findsNothing);

    await tapOn(t, find.text('Settings'));
    await tapOn(t, find.text('Show the guide again'));
    expect(app.guideStep, 1);
    expect(inCard('Check your money balance'), findsOneWidget);
  });

  testWidgets('left halfway on the form or in More: that part starts again from Home', (t) async {
    expect(((await open(t, step: 7)) as dynamic).guideStep, 5);
  });

  testWidgets('the guide waits for the top up question', (t) async {
    final prefs = {...readyPrefs}
      ..remove('own_number')
      ..remove('top_up_amount');
    final app = await open(t, step: 1, prefs: prefs);
    expect(find.byKey(const Key('top-up-sheet')), findsOneWidget);
    expect(card, findsNothing);
    expect(app.guideOn, isFalse);
  });

  group('morning reminder', () {
    final morning = {...readyPrefs}..remove('morning_until');
    final sheet = find.byKey(const Key('morning-sheet'));

    testWidgets('asks on the first open of the day; Later puts it off until tomorrow', (t) async {
      final app = await open(t, prefs: morning);
      expect(sheet, findsOneWidget);
      expect(find.text('Good morning'), findsWidgets);
      expect(find.byKey(const Key('morning-money')), findsOneWidget);
      expect(find.byKey(const Key('morning-airtime')), findsOneWidget);
      await t.tap(find.byKey(const Key('morning-later')));
      await t.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(app.settings.morningSnoozedUntil, DateTime(2027, 1, 9));
      expect(app.showMorning, isFalse);
    });

    testWidgets('one balance checked: a tick for it, Check for the other', (t) async {
      await open(t, prefs: {...morning, 'money_checked_at': DateTime(2027, 1, 8, 7, 45).millisecondsSinceEpoch});
      expect(find.byKey(const Key('morning-money-done')), findsOneWidget);
      expect(find.text('Checked 07:45'), findsOneWidget);
      expect(find.byKey(const Key('morning-airtime')), findsOneWidget);
    });

    testWidgets('yesterday does not count; both checked today: no reminder', (t) async {
      final yesterday = DateTime(2027, 1, 7, 18).millisecondsSinceEpoch;
      await open(t, prefs: {...morning, 'money_checked_at': yesterday, 'airtime_checked_at': yesterday});
      expect(sheet, findsOneWidget);
      expect(find.text('Last checked 7 Jan, 18:00'), findsNWidgets(2));
    });

    testWidgets('both checked today: no reminder', (t) async {
      final today = DateTime(2027, 1, 8, 7).millisecondsSinceEpoch;
      await open(t, prefs: {...morning, 'money_checked_at': today, 'airtime_checked_at': today});
      expect(sheet, findsNothing);
    });

    testWidgets('Check runs the real check; back on Home it asks for the other one', (t) async {
      final phone = readyPhone();
      final app = await open(t, prefs: morning, phone: phone);
      await t.tap(find.byKey(const Key('morning-money')));
      await t.pumpAndSettle();
      expect(find.byType(RunPage), findsOneWidget);
      expect(phone.lastDriver!.dialled, '*171#');
      // The check goes through, and the page closes by itself.
      final d = phone.lastDriver!;
      await screen(t, d, 'MainMenuAgent\n7) My Wallet');
      await screen(t, d, 'My Wallet\n1) Check Balance');
      await screen(t, d, 'Fee is GHS 0.00. Enter MM PIN');
      d.closed();
      await t.runAsync(() async {
        d.show('Current Balance: GHS 4,776.03, Available Balance: GHS 4,776.03', input: false);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.pumpAndSettle();
      expect(app.moneyCheckedToday, isTrue);
      expect(find.text('Balance checked'), findsOneWidget);
      expect(sheet, findsNothing); // not over the result
      await tapOn(t, find.text('Done'));
      expect(sheet, findsOneWidget);
      expect(find.byKey(const Key('morning-money-done')), findsOneWidget);
    });

    testWidgets('not on the day of the guide, and the other Home reminders wait for it', (t) async {
      final guided = await open(t, prefs: {...morning, 'guide_done_at': now.millisecondsSinceEpoch});
      expect(guided.showMorning, isFalse);
      expect(sheet, findsNothing);
    });

    testWidgets('the fingerprint reminder waits until the morning one is done', (t) async {
      final app = await open(t, prefs: {...morning}..remove('lock_reminder_until'));
      expect(sheet, findsOneWidget);
      expect(app.showLockReminder, isFalse);
      await t.tap(find.byKey(const Key('morning-later')));
      await t.pumpAndSettle();
      expect(app.showLockReminder, isTrue);
      expect(find.byKey(const Key('lock-reminder')), findsOneWidget);
    });
  });
}
