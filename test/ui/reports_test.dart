import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:pay_buddy/core/models.dart';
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
    expect(find.text('Est. commission'), findsNothing);
    expect(find.text('Rates'), findsNothing);
    expect(find.text('Daily volume (GH₵)'), findsOneWidget);
    // Lines, not bars: the busiest day (Monday 14, so far) is picked first.
    expect(find.text('Mon 14 Dec'), findsOneWidget);
    expect(find.text('In GH₵ 200.00'), findsOneWidget);
    expect(find.text('Out GH₵ 500.00'), findsOneWidget);
  });

  testWidgets('tapping the chart picks a day, but not one still to come', (t) async {
    await seeded(t);
    final chart = find.byKey(const Key('chart-lines'));
    // Sunday is in the future on Monday 14 Dec, so it stays on Monday.
    await t.tapAt(t.getBottomRight(chart) - const Offset(2, 20));
    await t.pumpAndSettle();
    expect(find.text('Mon 14 Dec'), findsOneWidget);
  });

  testWidgets('a finished week starts on the busiest day; tapping picks another', (t) async {
    final app = await t.runAsync(() async {
      final a = await makeApp(readyPhone(), prefs: readyPrefs, now: DateTime(2026, 12, 20, 10));
      await a.repo.insert(
        TxnRecord(
          type: TxnType.cashIn,
          status: TxnStatus.done,
          amount: 20000,
          createdAt: DateTime(2026, 12, 14, 8),
          number: '0241234567',
        ),
      );
      await a.repo.insert(
        TxnRecord(
          type: TxnType.cashOut,
          status: TxnStatus.done,
          amount: 30000,
          createdAt: DateTime(2026, 12, 16, 8),
          number: '0241234567',
        ),
      );
      await a.refresh();
      return a;
    });
    await pumpApp(t, app!);
    await tapOn(t, find.text('Reports'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pumpAndSettle();
    expect(find.text('Wed 16 Dec'), findsOneWidget);
    expect(find.text('Out GH₵ 300.00'), findsOneWidget);

    final chart = find.byKey(const Key('chart-lines'));
    await t.tapAt(t.getTopLeft(chart) + const Offset(32, 60));
    await t.pumpAndSettle();
    expect(find.text('Mon 14 Dec'), findsOneWidget);
    expect(find.text('In GH₵ 200.00'), findsOneWidget);

    await t.tapAt(t.getBottomRight(chart) - const Offset(14, 20));
    await t.pumpAndSettle();
    expect(find.text('Sun 20 Dec'), findsOneWidget);
    expect(find.text('In GH₵ 0.00'), findsOneWidget);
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
}
