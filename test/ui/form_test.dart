import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/ui/form/txn_form_page.dart';

import 'fakes.dart';

void main() {
  Future<void> openForm(WidgetTester t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    await tapOn(t, find.byKey(const Key('home-cashin')));
    expect(find.byType(TxnFormPage), findsOneWidget);
  }

  FilledButton cont(WidgetTester t) => t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'));

  testWidgets('MTN number gets a tick; float after is shown; confirm sheet', (t) async {
    await openForm(t);
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.pump();
    expect(find.text('MTN number'), findsOneWidget);
    await tapOn(t, find.widgetWithText(OutlinedButton, '200'));
    expect(find.text('Float after this: GH₵ 4,050.00'), findsOneWidget);
    expect(cont(t).onPressed, isNotNull);

    await tapOn(t, find.text('Continue'));
    expect(find.text('Confirm cash-in'), findsOneWidget);
    expect(find.text('024 123 4567'), findsWidgets);
    expect(find.text('GH₵ 200.00'), findsOneWidget);
    expect(find.text('SIM 1 · MTN'), findsWidgets);
    await tapOn(t, find.text('Edit'));
    expect(find.text('Confirm cash-in'), findsNothing);
  });

  testWidgets('other prefix only warns; cash-in over float is blocked', (t) async {
    await openForm(t);
    await t.enterText(find.byKey(const Key('number')), '0207654321');
    await t.enterText(find.byKey(const Key('amount')), '5,000.00');
    await t.pump();
    expect(find.textContaining('020 is not an MTN prefix'), findsOneWidget);
    expect(find.text('More than your float of GH₵ 4,250.00. Top up your float first.'), findsOneWidget);
    expect(cont(t).onPressed, isNull);

    // Cash-out is not limited by the float, and the warning doesn't block.
    await tapOn(t, find.text('Cash-out').last);
    expect(find.textContaining('More than your float'), findsNothing);
    expect(find.text('Float after this: GH₵ 9,250.00'), findsOneWidget);
    expect(cont(t).onPressed, isNotNull);
  });

  testWidgets('contact picker fills the number', (t) async {
    final phone = readyPhone()..contact = (number: '+233 55 000 0042', name: 'Esi');
    final app = await t.runAsync(() => makeApp(phone, prefs: readyPrefs));
    await pumpApp(t, app!);
    await t.pumpWidget(const SizedBox());
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-cashout')));
    await t.runAsync(() async {
      await t.tap(find.byTooltip('Pick from contacts'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await t.pump();
    expect(find.text('055 000 0042'), findsOneWidget);
    expect(TxnType.cashOut.label, 'Cash-out');
  });

  testWidgets('from 5 digits, numbers used before show up and a tap fills the number', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await t.runAsync(
      () => app!.repo.insert(
        TxnRecord(
          type: TxnType.cashIn,
          status: TxnStatus.done,
          createdAt: DateTime(2026, 12, 17),
          number: '0241234567',
          customerName: 'AMA MENSAH',
        ),
      ),
    );
    await pumpApp(t, app!);
    await tapOn(t, find.byKey(const Key('home-airtime')));

    Future<void> type(String text) async {
      await t.runAsync(() async {
        await t.enterText(find.byKey(const Key('number')), text);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await t.pump();
    }

    await type('0241');
    expect(find.byKey(const Key('known-numbers')), findsNothing);
    await type('02412');
    expect(find.byKey(const Key('known-numbers')), findsOneWidget);
    expect(find.text('AMA MENSAH'), findsOneWidget);

    await t.runAsync(() async {
      await t.tap(find.descendant(of: find.byKey(const Key('known-numbers')), matching: find.text('024 123 4567')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pump();
    expect(find.byKey(const Key('known-numbers')), findsNothing);
    expect(find.text('MTN number'), findsOneWidget);
  });
}
