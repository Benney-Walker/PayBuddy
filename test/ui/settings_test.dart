import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/state/app_state.dart';

import 'fakes.dart';

void main() {
  final now = DateTime(2026, 12, 14, 10, 50);

  Future<(AppState, FakePhone)> openSettings(WidgetTester t) async {
    final phone = readyPhone();
    final app = await t.runAsync(() async {
      final a = await makeApp(phone, prefs: readyPrefs, now: now);
      await a.repo.insert(
        TxnRecord(
          type: TxnType.cashIn,
          status: TxnStatus.done,
          amount: 20000,
          customerName: 'AMA MENSAH',
          number: '0241234567',
          txnId: '7412369852',
          createdAt: DateTime(2026, 12, 14, 10, 42),
        ),
      );
      return a;
    });
    await pumpApp(t, app!);
    await tapOn(t, find.text('Settings'));
    return (app, phone);
  }

  testWidgets('sections; no lock on opening the app', (t) async {
    await openSettings(t);
    for (final s in [
      'Phone',
      'Transactions',
      'Data',
      'Security',
      'Protect history',
      'Look',
      'Agent SIM',
      'Flow scripts',
      'Wait for network',
      'MTN prefixes',
      'Export to CSV',
      'Delete all history',
      'Theme',
    ]) {
      expect(find.text(s), findsWidgets, reason: s);
    }
    expect(find.text('30 s'), findsOneWidget);
    expect(find.text('PayBuddy 1.2.3 · Powered by Bynex Labs'), findsOneWidget);
  });

  testWidgets('flow page shows the fixed steps and cannot be edited', (t) async {
    await openSettings(t);
    await tapOn(t, find.text('Flow scripts'));
    expect(find.text('Version 2 · Checked on *171#'), findsNWidgets(2)); // cash-in and to agent
    await tapOn(t, find.text('Cash-in flow'));
    expect(find.text('Dial *171# on SIM 1'), findsOneWidget);
    expect(find.text('Send 3'), findsOneWidget);
    expect(find.text('Send the customer number'), findsNWidgets(2));
    expect(find.text('Send the amount'), findsOneWidget);
    expect(find.text('Stop. Agent checks name and types PIN'), findsOneWidget);
    expect(find.text('Edit steps'), findsNothing);
    expect(find.text('Import file'), findsNothing);
  });

  testWidgets('CSV export shares a file', (t) async {
    final (_, phone) = await openSettings(t);
    await t.runAsync(() async {
      await t.tap(find.text('Export to CSV'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(find.text('Today'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(find.text('1 transaction · 14 Dec'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.text('Share'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    final csv = phone.shared['paybuddy_2026-12-14_to_2026-12-14.csv']!;
    expect(csv, contains('"0241234567"'));
    expect(csv, contains('"7412369852"'));
  });

  testWidgets('delete all history asks first', (t) async {
    final (app, _) = await openSettings(t);
    await tapOn(t, find.text('Delete all history'));
    expect(find.text('Delete all history?'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.text('Delete'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect((await t.runAsync(() => app.repo.list()))!, isEmpty);
  });

  testWidgets('protect history: turning it on asks for the phone lock, then guards delete and export', (t) async {
    final (app, phone) = await openSettings(t);
    await tapOn(t, find.text('Protect history'));
    await t.runAsync(() async {
      await t.tap(find.text('Turn on'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(app.historyLock, isTrue);
    expect(phone.authAsked, 1);

    // A wrong fingerprint / PIN: nothing is deleted.
    phone.passAuth = false;
    await tapOn(t, find.text('Delete all history'));
    await t.runAsync(() async {
      await t.tap(find.text('Delete'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(phone.authAsked, 2);
    expect((await t.runAsync(() => app.repo.list()))!, hasLength(1));

    // ...and the export sheet doesn't open.
    await t.runAsync(() async {
      await t.tap(find.text('Export to CSV'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(phone.authAsked, 3);
    expect(find.text('Share'), findsNothing);
  });

  testWidgets('protect history needs a screen lock on the phone', (t) async {
    final (app, phone) = await openSettings(t);
    phone.secure = false;
    await tapOn(t, find.text('Protect history'));
    await t.runAsync(() async {
      await t.tap(find.text('Turn on'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(find.text('Set a screen lock first'), findsOneWidget);
    expect(app.historyLock, isFalse);
    expect(phone.authAsked, 0);
  });
}
