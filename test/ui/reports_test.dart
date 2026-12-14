import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/rules.dart';
import 'package:pay_buddy/state/app_state.dart';

import 'fakes.dart';

void main() {
  // Monday 14 December 2026.
  final now = DateTime(2026, 12, 14, 10, 50);

  Future<AppState> seeded(WidgetTester t) async {
    final app = await t.runAsync(() async {
      final a = await makeApp(readyPhone(), prefs: readyPrefs, now: now);
      Future<void> add(TxnType type, TxnStatus s, int amount, DateTime at) =>
          a.repo.insert(TxnRecord(type: type, status: s, amount: amount, createdAt: at, number: '0241234567'));
      await add(TxnType.cashIn, TxnStatus.done, 20000, DateTime(2026, 12, 14, 8));
      await add(TxnType.cashOut, TxnStatus.done, 50000, DateTime(2026, 12, 14, 9));
      await add(TxnType.cashIn, TxnStatus.failed, 15000, DateTime(2026, 12, 14, 9, 30));
      await add(TxnType.cashIn, TxnStatus.done, 99900, DateTime(2026, 12, 12, 18)); // last week
      await add(TxnType.cashIn, TxnStatus.done, 10000, DateTime(2026, 12, 2, 18)); // this month
      await a.refresh();
      return a;
    });
    await pumpApp(t, app!);
    await tapOn(t, find.text('Reports'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pumpAndSettle();
    return app;
  }

  Future<void> pick(WidgetTester t, String label) async {
    await t.runAsync(() async {
      await t.tap(find.text(label));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
  }

  testWidgets('this week by default, with tiles and chart', (t) async {
    await seeded(t);
    expect(find.text('14 – 20 Dec'), findsOneWidget);
    expect(find.text('GH₵ 200.00'), findsOneWidget);
    expect(find.text('GH₵ 500.00'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('2 done · 1 failed'), findsOneWidget);
    expect(find.text('Set your rates'), findsOneWidget);
    expect(find.text('Daily volume (GH₵)'), findsOneWidget);
    expect(find.text('Mon'), findsOneWidget);
    expect(find.text('Sun'), findsOneWidget);
  });

  testWidgets('this month adds earlier days; today hides the chart', (t) async {
    await seeded(t);
    await pick(t, 'This month');
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('GH₵ 1,299.00'), findsOneWidget); // 200 + 999 + 100
    expect(find.text('5'), findsOneWidget);

    await pick(t, 'Today');
    expect(find.text('14 Dec'), findsOneWidget);
    expect(find.text('Daily volume (GH₵)'), findsNothing);
  });

  testWidgets('rates sheet sets the commission estimate', (t) async {
    final app = await seeded(t);
    await tapOn(t, find.text('Rates'));
    expect(find.text('Commission rates'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(0), '1');
    await t.enterText(find.byType(TextField).at(2), '0.5');
    await tapOn(t, find.text('Save rates'));
    expect(app.commission(TxnType.cashIn)?.percent, 1);
    // 1% of 200 + 0.5% of 500 = 2.00 + 2.50
    expect(find.text(formatCedis(450)), findsOneWidget);
    expect(find.text('From your rates'), findsOneWidget);
  });
}
