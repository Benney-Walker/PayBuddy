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
    expect(find.text('Updated 10:42'), findsOneWidget);
    expect(find.text('₵200'), findsOneWidget); // cash-in today (failed one not counted)
    expect(find.text('₵500'), findsOneWidget);
    expect(find.text('₵10'), findsOneWidget); // airtime today
    expect(find.text('1 today'), findsNWidgets(3));
    expect(find.text('Total today'), findsNothing);
    expect(find.byKey(const Key('home-balance')), findsOneWidget); // Check button in the float card
    expect(find.text('Balance check'), findsNothing);
    for (final k in ['home-cashin', 'home-cashout', 'home-toagent', 'home-airtime', 'home-mashup', 'home-more']) {
      expect(find.byKey(Key(k)), findsOneWidget);
    }
    app.snoozeLockReminder();
    await t.pumpAndSettle();
    for (final label in ['MONEY', 'AIRTIME & DATA', 'YOUR SHORTCUTS']) {
      expect(find.text(label), findsOneWidget);
    }
    // Recent moved off Home: History has it.
    expect(find.text('Recent'), findsNothing);
    expect(find.text('Ama Mensah'), findsNothing);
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

  testWidgets('Mashup, commission and the bundles say coming soon until their menu steps are built', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    await tapOn(t, find.byKey(const Key('home-commission')));
    expect(find.text('Check commission is coming soon.'), findsOneWidget);
    await t.pump(const Duration(seconds: 3)); // the message goes away
    await tapOn(t, find.byKey(const Key('home-mashup')));
    expect(find.text('Mashup is coming soon.'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await tapOn(t, find.byKey(const Key('home-more')));
    expect(find.text('Data bundle'), findsOneWidget);
    expect(find.text('Midnight bundle'), findsOneWidget);
    expect(find.text('Coming soon'), findsNWidgets(2));
    expect(find.text('Add'), findsNothing);
  });

  testWidgets('one added in More shows under Your shortcuts, and leaves when removed', (t) async {
    const items = [
      ReadyMade(id: 'a', name: 'Test one', tag: 'Tag', about: 'About', type: TxnType.airtime),
      ReadyMade(id: 'b', name: 'Test two', tag: 'Tag', about: 'About', type: TxnType.airtime),
    ];
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs, readyMade: items));
    await pumpApp(t, app!);
    expect(find.byKey(const Key('shortcut-a')), findsNothing);
    await tapOn(t, find.byKey(const Key('home-more')));
    await tapOn(t, find.byKey(const Key('ready-b')));
    await tapOn(t, find.byKey(const Key('ready-a')));
    expect(find.text('Added'), findsNWidgets(2));
    expect(app.settings.shortcuts, ['b', 'a']); // kept for next time, in the order added
    await tapOn(t, find.byKey(const Key('ready-b')));
    await tapOn(t, find.byType(BackButton));
    expect(find.byKey(const Key('shortcut-b')), findsNothing);
    await tapOn(t, find.byKey(const Key('shortcut-a')));
    expect(find.text('Continue'), findsOneWidget); // its form opened
  });

  testWidgets('home fits a small phone with large text', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    t.view.physicalSize = const Size(960, 1920); // 320 wide
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.scrollUntilVisible(find.text('YOUR SHORTCUTS'), 100, scrollable: find.byType(Scrollable).first);
    expect(t.takeException(), isNull);
  });
}
