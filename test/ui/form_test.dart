import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/ui/form/txn_form_page.dart';
import 'package:pay_buddy/ui/run/run_page.dart';

import 'fakes.dart';

void main() {
  Future<void> openForm(WidgetTester t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    await tapOn(t, find.byKey(const Key('home-cashin')));
    expect(find.byType(TxnFormPage), findsOneWidget);
  }

  FilledButton cont(WidgetTester t) => t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'));

  testWidgets('MTN number gets a tick; float after is shown; Continue starts the run', (t) async {
    await openForm(t);
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.pump();
    expect(find.text('MTN number'), findsOneWidget);
    await tapOn(t, find.widgetWithText(OutlinedButton, '200'));
    expect(find.text('Balance after this: GH₵ 4,050.00'), findsOneWidget);
    expect(cont(t).onPressed, isNotNull);

    await tapOn(t, find.text('Continue'));
    expect(find.text('Start'), findsNothing);
    expect(find.byType(RunPage), findsOneWidget);
    // Cancel the run so no timer is left behind.
    await t.runAsync(() async {
      await t.tap(find.text('Cancel'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('New transaction'), findsOneWidget);
  });

  testWidgets('other prefix only warns; cash-in over float is blocked', (t) async {
    await openForm(t);
    await t.enterText(find.byKey(const Key('number')), '0207654321');
    await t.enterText(find.byKey(const Key('amount')), '5,000.00');
    await t.pump();
    expect(find.textContaining('020 is not an MTN prefix'), findsOneWidget);
    expect(find.text('More than your balance of GH₵ 4,250.00. Top up your balance first.'), findsOneWidget);
    expect(cont(t).onPressed, isNull);

    // Cash-out is not limited by the float, and the warning doesn't block.
    await tapOn(t, find.text('Cash-out').last);
    expect(find.textContaining('More than your float'), findsNothing);
    expect(find.text('Balance after this: GH₵ 9,250.00'), findsOneWidget);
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

  bool focused(WidgetTester t, String key) => t
      .widget<EditableText>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(EditableText)))
      .focusNode
      .hasFocus;

  testWidgets('number stops at 10 digits and moves on to Amount; the tick key continues', (t) async {
    await openForm(t);
    await t.tap(find.byKey(const Key('number')));
    await t.pump();
    await t.enterText(find.byKey(const Key('number')), '024123456');
    await t.pump();
    expect(focused(t, 'number'), isTrue);
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.pump();
    expect(focused(t, 'amount'), isTrue);

    // An 11th digit is refused.
    await t.enterText(find.byKey(const Key('number')), '02412345678');
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const Key('number'))).controller!.text, '0241234567');

    await t.enterText(find.byKey(const Key('amount')), '200');
    await t.pump();
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.byType(RunPage), findsOneWidget);
    // Cancel the run so no timer is left behind.
    await t.runAsync(() async {
      await t.tap(find.text('Cancel'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('New transaction'), findsOneWidget);
  });

  testWidgets('Continue stays above the open keyboard; all four type tiles fit', (t) async {
    await openForm(t);
    t.view.viewInsets = const FakeViewPadding(bottom: 900);
    await t.pumpAndSettle();
    expect(find.text('Continue').hitTestable(), findsOneWidget);
    for (final label in ['Cash-in', 'Cash-out', 'Airtime', 'To agent']) {
      expect(
        find.descendant(
          of: find.byKey(Key('type-${TxnType.values.firstWhere((x) => x.label == label).id}')),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
    }
    await tapOn(t, find.byKey(Key('type-${TxnType.toAgent.id}')));
    expect(find.text('Agent number'), findsOneWidget);
  });

  testWidgets('only To agent has the optional reference: no special characters, 30 at most', (t) async {
    await openForm(t);
    expect(find.byKey(const Key('reference')), findsNothing);
    await tapOn(t, find.byKey(Key('type-${TxnType.toAgent.id}')));
    expect(find.text('Reference (optional)'), findsOneWidget);
    expect(find.text('Leave it empty and PayBuddy sends 00.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('reference')), 'Kofi #shop! 12');
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const Key('reference'))).controller!.text, 'Kofi shop 12');
    await t.enterText(find.byKey(const Key('reference')), 'A' * 40);
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const Key('reference'))).controller!.text.length, 30);
    await tapOn(t, find.byKey(Key('type-${TxnType.cashIn.id}')));
    expect(find.byKey(const Key('reference')), findsNothing);
  });
}
