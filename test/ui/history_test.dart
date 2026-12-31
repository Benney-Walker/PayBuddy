import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/state/app_state.dart';
import 'package:pay_buddy/ui/history/history_detail_page.dart';

import 'fakes.dart';

void main() {
  final now = DateTime(2026, 12, 14, 10, 50);

  Future<AppState> seeded(WidgetTester t) async {
    final app = await t.runAsync(() async {
      final a = await makeApp(readyPhone(), prefs: readyPrefs, now: now);
      Future<void> add(TxnType type, TxnStatus s, int amount, String? name, String number, DateTime at, {String? id}) =>
          a.repo.insert(
            TxnRecord(
              type: type,
              status: s,
              amount: amount,
              customerName: name,
              number: number,
              createdAt: at,
              txnId: id,
              simLabel: 'SIM 1 · MTN',
              rawMessage: 'Cash In of GHS 200.00 to AMA MENSAH successful. Transaction ID: 7412369852.',
            ),
          );
      await add(
        TxnType.cashIn,
        TxnStatus.done,
        20000,
        'AMA MENSAH',
        '0241234567',
        DateTime(2026, 12, 14, 10, 42),
        id: '7412369852',
      );
      await add(
        TxnType.cashOut,
        TxnStatus.needsCheck,
        100000,
        'Esi Owusu',
        '0550000042',
        DateTime(2026, 12, 14, 9, 31),
      );
      await add(TxnType.cashIn, TxnStatus.done, 8000, 'Yaw Asante', '0247717719', DateTime(2026, 12, 13, 18, 2));
      await a.refresh();
      return a;
    });
    await pumpApp(t, app!);
    await tapOn(t, find.text('History'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pumpAndSettle();
    return app;
  }

  testWidgets('today by default, with day totals', (t) async {
    await seeded(t);
    expect(find.text('Ama Mensah'), findsWidgets);
    expect(find.text('Esi Owusu'), findsOneWidget);
    expect(find.text('Yaw Asante'), findsNothing);
    expect(find.text('Needs check'), findsOneWidget);
    expect(find.text('In ₵200 · Out ₵0 · 2 txns'), findsOneWidget);
  });

  testWidgets('filter sheet: last 7 days shows yesterday too', (t) async {
    await seeded(t);
    await tapOn(t, find.text('Today').first);
    expect(find.text('Filter'), findsOneWidget);
    expect(find.text('Balance check'), findsNothing);
    expect(find.text('Commission check'), findsNothing);
    await t.runAsync(() async {
      await t.tap(find.text('Last 7 days'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(find.text('Show 3 results'), findsOneWidget);
    await t.ensureVisible(find.text('Show 3 results')); // more types in the sheet now
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(find.text('Show 3 results'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(find.text('Yaw Asante'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
  });

  testWidgets('search and detail', (t) async {
    await seeded(t);
    await t.runAsync(() async {
      await t.enterText(find.byType(TextField), '7412');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(find.text('Esi Owusu'), findsNothing);
    await tapOn(t, find.text('Ama Mensah').last);
    expect(find.byType(HistoryDetailPage), findsOneWidget);
    expect(find.text('Cash-in · Done'), findsOneWidget);
    expect(find.text('7412369852'), findsOneWidget);
    expect(find.text('Copy ID'), findsOneWidget);
    expect(find.text('Repeat'), findsOneWidget);
  });
}
