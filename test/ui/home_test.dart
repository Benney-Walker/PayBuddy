import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';

import 'fakes.dart';

void main() {
  testWidgets('home shows float with Check, three today tiles, three actions and 4 recent', (t) async {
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
    for (final k in ['home-cashin', 'home-cashout', 'home-airtime']) {
      expect(find.byKey(Key(k)), findsOneWidget);
    }
    expect(find.text('Ama Mensah'), findsOneWidget);
    expect(find.text('Cash-in · 024 *** 4567 · 10:42'), findsOneWidget);
    expect(find.text('Yesterday'), findsNothing); // only 4 recent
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
}
