import 'package:flutter/material.dart';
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

  testWidgets('sections, no app lock', (t) async {
    await openSettings(t);
    for (final s in [
      'Phone',
      'Transactions',
      'Data',
      'Look',
      'Agent SIM',
      'Flow scripts',
      'Wait for network',
      'MTN prefixes',
      'Export to CSV',
      'Commission rates',
      'Delete all history',
      'Theme',
    ]) {
      expect(find.text(s), findsWidgets, reason: s);
    }
    expect(find.textContaining('lock', findRichText: true), findsNothing);
    expect(find.text('30 s'), findsOneWidget);
    expect(find.textContaining('not made by or affiliated with MTN'), findsOneWidget);
  });

  testWidgets('flow page shows the steps and edits save a new version', (t) async {
    final (app, _) = await openSettings(t);
    await tapOn(t, find.text('Flow scripts'));
    await tapOn(t, find.text('Cash-in flow'));
    expect(find.text('Dial *171# on SIM 1'), findsOneWidget);
    expect(find.text('Pick "Cash In"'), findsOneWidget);
    expect(find.text('Stop. Agent checks name and types PIN'), findsOneWidget);

    await tapOn(t, find.text('Edit steps'));
    await t.enterText(
      find.byWidgetPredicate((w) => w is TextField && w.controller?.text == 'Cash In').first,
      'Cash-In',
    );
    await t.runAsync(() async {
      await t.ensureVisible(find.text('Save'));
      await t.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    final s = app.flows.forType(TxnType.cashIn);
    expect(s.version, 2);
    expect(app.flows.isCustom(TxnType.cashIn), isTrue);
    expect(s.steps[1].expect, ['Cash-In']);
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
}
