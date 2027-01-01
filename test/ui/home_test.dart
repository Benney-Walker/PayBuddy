import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/ready_made.dart';

import 'fakes.dart';

void main() {
  // The real font: the test default is far wider, so layouts would overflow
  // that fit on a phone.
  setUpAll(() async {
    final inter = FontLoader('Inter');
    for (final w in [400, 500, 600, 700, 800]) {
      inter.addFont(File('assets/fonts/Inter-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await inter.load();
  });

  testWidgets('home shows float with Check, three today tiles and the labelled sections', (t) async {
    final now = DateTime(2026, 12, 14, 10, 50);
    final app = await t.runAsync(() async {
      final a = await makeApp(readyPhone(), prefs: readyPrefs, now: now);
      Future<void> add(TxnType type, TxnStatus s, int amount, String name, int minutes) => a.repo.insert(
        TxnRecord(
          type: type,
          status: s,
          amount: amount,
          customerName: name,
          number: '0241234567',
          createdAt: now.subtract(Duration(minutes: minutes)),
        ),
      );
      await add(TxnType.cashIn, TxnStatus.done, 20000, 'AMA MENSAH', 8);
      await add(TxnType.cashOut, TxnStatus.done, 50000, 'Kwame Boateng', 35);
      await add(TxnType.cashIn, TxnStatus.failed, 15000, 'Unknown', 52);
      await add(TxnType.airtime, TxnStatus.done, 1000, 'Airtime', 55);
      await add(TxnType.cashIn, TxnStatus.done, 99900, 'Yesterday', 60 * 24);
      a.settings.setFloat(425000, now.subtract(const Duration(minutes: 8)));
      await a.refresh();
      return a;
    });
    await pumpApp(t, app!);

    expect(find.text('Good morning'), findsOneWidget);
    expect(find.text('SIM 1 · MTN'), findsOneWidget);
    expect(find.text('GH₵ 4,250.00'), findsOneWidget);
    expect(find.text('10:42'), findsOneWidget);
    expect(find.text('₵200'), findsOneWidget); // cash-in today (failed one not counted)
    expect(find.text('₵500'), findsOneWidget);
    expect(find.text('₵10'), findsOneWidget); // airtime today
    expect(find.text('1 today'), findsNWidgets(3));
    expect(find.text('Total today'), findsNothing);
    expect(find.byKey(const Key('home-balance')), findsOneWidget); // Check button in the float card
    expect(find.text('Balance check'), findsNothing);
    for (final k in ['home-cashin', 'home-cashout', 'home-toagent', 'home-airtime', 'home-more']) {
      expect(find.byKey(Key(k)), findsOneWidget);
    }
    app.snoozeLockReminder();
    await t.pumpAndSettle();
    for (final label in ['MONEY', 'CUSTOM OPERATIONS']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('YOUR SHORTCUTS'), findsNothing); // removed (Ben, 29 Dec)
    // Recent moved off Home: History has it.
    expect(find.text('Recent'), findsNothing);
    expect(find.text('Ama Mensah'), findsNothing);
  });

  testWidgets('airtime left: shown on the balance card, low from GH₵ 20 down', (t) async {
    final app = (await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs)))!;
    await pumpApp(t, app);
    String shown() => t.widget<Text>(find.byKey(const Key('airtime-left'))).data!;
    expect(shown(), 'GH₵ —');
    expect(find.byKey(const Key('airtime-low')), findsNothing); // not known is not low
    Future<void> set(int pesewas) async {
      app.settings.setAirtimeLeft(pesewas, DateTime(2026, 12, 31));
      await t.runAsync(app.refresh);
      await t.pump();
    }

    await set(2001);
    expect(shown(), 'GH₵ 20.01');
    expect(find.text('Airtime balance'), findsOneWidget);
    // Check commission is no longer on the card (Ben, 1 Jan: it is in More).
    expect(find.byKey(const Key('home-commission')), findsNothing);
    expect(find.text('Check commission'), findsNothing);
    await set(2000);
    expect(find.text('Low'), findsOneWidget);

    // Another SIM has its own airtime.
    app.chooseSim(app.sims.last);
    await t.pump();
    expect(shown(), 'GH₵ —');
  });

  test('a bundle paid by airtime comes off the airtime left once it went through', () async {
    final now = DateTime(2026, 12, 31, 12);
    final app = await makeApp(readyPhone(), prefs: readyPrefs, now: now);
    Future<TxnRecord> bundle(TxnType type, DateTime at) => app.record(
      TxnRecord(type: type, status: TxnStatus.needsCheck, amount: 500, number: '0241234567', createdAt: at),
    );
    app.settings.setAirtimeLeft(3000, now.subtract(const Duration(hours: 1)));
    final first = await bundle(TxnType.dataBundleAirtime, now);
    final second = await bundle(TxnType.midnightBundleAirtime, now);
    expect(app.airtimeLeft, 3000); // not answered yet
    final settled = await app.settle(first, wentThrough: true);
    expect(app.airtimeLeft, 2500);
    await app.settle(settled, wentThrough: true); // only once
    expect(app.airtimeLeft, 2500);
    await app.settle(second, wentThrough: true);
    expect(app.airtimeLeft, 2000);
    await app.settle(await bundle(TxnType.dataBundleAirtime, now), wentThrough: false);
    await app.settle(await bundle(TxnType.dataBundle, now), wentThrough: true); // MoMo paid
    expect(app.airtimeLeft, 2000);
    // Confirmed by MTN at once: comes off when saved, and never again.
    final done = await app.record(
      TxnRecord(
        type: TxnType.dataBundleAirtime,
        status: TxnStatus.done,
        amount: 300,
        number: '0241234567',
        createdAt: now,
      ),
    );
    expect(app.airtimeLeft, 1700);
    await app.settle(done, wentThrough: true);
    expect(app.airtimeLeft, 1700);
    app.settings.setAirtimeLeft(2000, app.settings.airtimeLeftAt!);
    // Bought before the last check, which already shows it.
    await app.settle(
      await bundle(TxnType.dataBundleAirtime, now.subtract(const Duration(hours: 2))),
      wentThrough: true,
    );
    expect(app.airtimeLeft, 2000);
  });

  testWidgets('reminds to protect history until it is on; Later hides it for a day', (t) async {
    final now = DateTime(2026, 12, 14, 10, 50);
    final phone = readyPhone();
    final app = await t.runAsync(() => makeApp(phone, prefs: readyPrefs, now: now));
    await pumpApp(t, app!);
    expect(find.byKey(const Key('lock-reminder')), findsOneWidget);
    await tapOn(t, find.text('Later'));
    expect(find.byKey(const Key('lock-reminder')), findsNothing);
    expect(app.settings.lockReminderSnoozedUntil, now.add(const Duration(days: 1)));
    expect(app.showLockReminder, isFalse);

    // Turned on: no more reminders.
    app.settings.lockReminderSnoozedUntil = null;
    await t.runAsync(() => app.setHistoryLock(true));
    expect(app.showLockReminder, isFalse);
  });

  testWidgets('More has both bundles twice: paid by MoMo, then paid by airtime (Ben, 30 Dec)', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    expect(find.text('Mashup'), findsNothing);
    await tapOn(t, find.byKey(const Key('home-more')));
    expect(find.text('Data bundle'), findsNWidgets(2));
    expect(find.text('Midnight bundle'), findsNWidgets(2));
    final airtime = t.getTopLeft(find.text('Paid by airtime')).dy;
    double y(String id) => t.getTopLeft(find.byKey(Key('ready-$id'))).dy;
    expect(t.getTopLeft(find.text('Paid by MoMo')).dy, lessThan(y('data_bundle')));
    expect(y('midnight_bundle'), lessThan(airtime));
    expect(y('data_bundle_airtime'), greaterThan(airtime));
    expect(y('midnight_bundle_airtime'), greaterThan(airtime));
    expect(find.text('Coming soon'), findsNothing);
    expect(find.text('Add'), findsNWidgets(5));
  });

  testWidgets('Check commission: off the card, added from More, then runs from Home (Ben, 1 Jan)', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    expect(find.byKey(const Key('home-commission')), findsNothing);
    expect(find.byKey(const Key('shortcut-commission')), findsNothing); // not there until added

    await tapOn(t, find.byKey(const Key('home-more')));
    // Its own "Checks" group, after the two bundle groups.
    expect(t.getTopLeft(find.text('Checks')).dy, greaterThan(t.getTopLeft(find.text('Paid by airtime')).dy));
    expect(
      t.getTopLeft(find.byKey(const Key('ready-commission'))).dy,
      greaterThan(t.getTopLeft(find.text('Checks')).dy),
    );
    await tapOn(t, find.byKey(const Key('ready-commission')));
    expect(find.text('Added'), findsOneWidget);
    await tapOn(t, find.byType(BackButton));

    expect(find.byKey(const Key('shortcut-commission')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('shortcut-commission')), matching: find.text('Commission')),
      findsOneWidget,
    );
  });

  testWidgets('added ones join Airtime\'s row, four to a row; More fills what is left', (t) async {
    final items = [
      for (final id in ['a', 'b', 'c', 'd']) ReadyMade(id: id, name: 'Test $id', about: 'About', type: TxnType.airtime),
    ];
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs, readyMade: items));
    await pumpApp(t, app!);
    app.snoozeLockReminder();
    await t.pumpAndSettle();
    Rect at(String key) => t.getRect(find.byKey(Key(key)));
    final airtime = at('home-airtime');
    Future<void> add(String id, {bool on = true}) async {
      app.setShortcut(items.firstWhere((r) => r.id == id), on);
      await t.pumpAndSettle();
      expect(at('home-airtime').size, airtime.size); // Airtime keeps its size
    }

    // More starts filling the row and shrinks by one button for each added.
    double cells(int n) => airtime.width * n + 8 * (n - 1);
    expect(at('home-more').width, moreOrLessEquals(cells(3)));
    await add('b');
    expect(at('home-more').width, moreOrLessEquals(cells(2)));
    await add('a');
    expect(at('home-more').width, moreOrLessEquals(cells(1)));
    expect(at('shortcut-b').left, lessThan(at('shortcut-a').left)); // in the order added
    expect(at('home-more').top, airtime.top);

    // Four in the row: More goes to the next row and fills it again.
    await add('c');
    expect(at('shortcut-c').top, airtime.top);
    expect(at('home-more').top, greaterThan(airtime.bottom));
    expect(at('home-more').width, moreOrLessEquals(cells(4)));
    await add('d');
    expect(at('shortcut-d').top, at('home-more').top);
    expect(at('home-more').width, moreOrLessEquals(cells(3)));

    // Removed: the others move up.
    await add('b', on: false);
    expect(at('shortcut-d').top, airtime.top);
    expect(at('home-more').width, moreOrLessEquals(cells(4)));
    await tapOn(t, find.byKey(const Key('shortcut-a')));
    expect(find.text('Continue'), findsOneWidget); // its form opened
  });

  testWidgets('Add in More puts the bundle on Home, and tapping again removes it', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    await tapOn(t, find.byKey(const Key('home-more')));
    await tapOn(t, find.byKey(const Key('ready-midnight_bundle')));
    expect(find.text('Added'), findsOneWidget);
    expect(app.settings.shortcuts, ['midnight_bundle']); // kept for next time
    await tapOn(t, find.byType(BackButton));
    expect(find.byKey(const Key('shortcut-midnight_bundle')), findsOneWidget);
    await tapOn(t, find.byKey(const Key('home-more')));
    await tapOn(t, find.byKey(const Key('ready-midnight_bundle')));
    await tapOn(t, find.byType(BackButton));
    expect(find.byKey(const Key('shortcut-midnight_bundle')), findsNothing);
  });

  testWidgets('bundles on Home carry a MoMo or Airtime tag (Ben, 30 Dec)', (t) async {
    final app = await t.runAsync(
      () => makeApp(
        readyPhone(),
        prefs: {
          ...readyPrefs,
          'shortcuts': ['data_bundle', 'data_bundle_airtime'],
        },
      ),
    );
    await pumpApp(t, app!);
    Finder inside(String id, String text) =>
        find.descendant(of: find.byKey(Key('shortcut-$id')), matching: find.text(text));
    expect(inside('data_bundle', 'Data'), findsOneWidget);
    expect(inside('data_bundle', 'MoMo'), findsOneWidget);
    expect(inside('data_bundle_airtime', 'Data'), findsOneWidget);
    expect(inside('data_bundle_airtime', 'Airtime'), findsOneWidget);
    await tapOn(t, find.byKey(const Key('shortcut-data_bundle_airtime')));
    // The form's box for it carries the same tag.
    final box = find.byKey(const Key('type-data_bundle_airtime'));
    expect(find.descendant(of: box, matching: find.text('Airtime')), findsOneWidget);
  });

  testWidgets('home fits a small phone with large text', (t) async {
    final app = await t.runAsync(
      () => makeApp(
        readyPhone(),
        prefs: {
          ...readyPrefs,
          'shortcuts': ['data_bundle', 'midnight_bundle', 'data_bundle_airtime', 'midnight_bundle_airtime'],
        },
      ),
    );
    await pumpApp(t, app!);
    t.view.physicalSize = const Size(960, 1920); // 320 wide
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.scrollUntilVisible(find.byKey(const Key('home-more')), 100, scrollable: find.byType(Scrollable).first);
    expect(t.takeException(), isNull);
  });
}
