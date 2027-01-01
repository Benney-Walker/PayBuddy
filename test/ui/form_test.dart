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

  Finder tab(TxnType type) => find.byKey(Key('type-${type.id}'));

  String text(WidgetTester t, String key) => t.widget<TextField>(find.byKey(Key(key))).controller!.text;

  /// Cancels the run so no timer is left behind.
  Future<void> cancelRun(WidgetTester t) async {
    await t.runAsync(() async {
      await t.tap(find.text('Cancel'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
  }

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

  testWidgets('other prefix only warns, and neither does the balance block', (t) async {
    await openForm(t);
    await t.enterText(find.byKey(const Key('number')), '0207654321');
    await t.enterText(find.byKey(const Key('amount')), '5,000.00');
    await t.pump();
    expect(find.textContaining('020 is not an MTN prefix'), findsOneWidget);
    expect(find.textContaining('Balance after this'), findsNothing);
    expect(cont(t).onPressed, isNotNull);

    // Cash-out adds to the balance.
    await tapOn(t, find.text('Cash-out').last);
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

  testWidgets('from 3 digits, numbers used before show up and a tap fills the number', (t) async {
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

    await type('02');
    expect(find.byKey(const Key('known-numbers')), findsNothing);
    await type('024');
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

  testWidgets('over the balance: the warning slides in from the right; closing, checking and sending all work', (
    t,
  ) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-cashin')));
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.enterText(find.byKey(const Key('amount')), '5000');
    await t.pump();
    final card = find.byKey(const Key('low-balance'));

    await t.tap(find.text('Continue'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    final onTheWay = t.getRect(card).left;
    expect(onTheWay, greaterThan(12));
    await t.pumpAndSettle();
    expect(t.getRect(card).left, 12);
    expect(t.getRect(card).top, lessThan(100));
    expect(
      find.text('The last balance PayBuddy saw was GH₵\u00A04,250.00. Continue if you have enough balance.'),
      findsOneWidget,
    );

    // A tap outside only closes it.
    await t.tapAt(const Offset(195, 700));
    await t.pumpAndSettle();
    expect(card, findsNothing);
    expect(find.byType(RunPage), findsNothing);
    expect(phone.lastDriver, isNull);

    // Check balance runs the check, then the form is back as it was typed.
    await tapOn(t, find.text('Continue'));
    await tapOn(t, find.byKey(const Key('low-balance-check')));
    expect(find.byType(RunPage), findsOneWidget);
    expect(phone.lastDriver!.dialled, '*171#');
    await cancelRun(t);
    expect(find.byType(TxnFormPage), findsOneWidget);
    expect(text(t, 'number'), '0241234567');
    expect(text(t, 'amount'), '5000');

    // With the new balance there is nothing to warn about.
    app.settings.setFloat(900000, DateTime(2026, 12, 31));
    await t.runAsync(app.refresh);
    await t.pumpAndSettle();
    expect(find.text('Balance after this: GH₵ 4,000.00'), findsOneWidget);
    app.settings.setFloat(425000, DateTime(2026, 12, 31));
    await t.runAsync(app.refresh);
    await t.pumpAndSettle();

    await tapOn(t, find.text('Continue'));
    await tapOn(t, find.byKey(const Key('low-balance-send')));
    expect(find.byType(RunPage), findsOneWidget);
    await cancelRun(t);
  });

  testWidgets('cash-out never warns about the balance; airtime does', (t) async {
    final app = (await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs)))!;
    await pumpApp(t, app);
    final card = find.byKey(const Key('low-balance'));
    await tapOn(t, find.byKey(const Key('home-airtime')));
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.enterText(find.byKey(const Key('amount')), '5000');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    expect(card, findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(card, findsNothing);
    await tapOn(t, find.byType(BackButton));
    await tapOn(t, find.byKey(const Key('home-cashout')));
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.enterText(find.byKey(const Key('amount')), '5000');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    expect(card, findsNothing);
    expect(find.byType(RunPage), findsOneWidget);
    await cancelRun(t);
  });

  testWidgets('many matches: a short list that scrolls to every one and leaves with the number field', (t) async {
    final app = (await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs)))!;
    await t.runAsync(() async {
      for (var i = 0; i < 40; i++) {
        await app.repo.insert(
          TxnRecord(
            type: TxnType.cashIn,
            status: TxnStatus.done,
            createdAt: DateTime(2026, 12, 1, 0, i),
            number: '02400000${10 + i}',
          ),
        );
      }
    });
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-cashin')));
    final amountTop = t.getRect(find.byKey(const Key('amount'))).top;
    await t.runAsync(() async {
      await t.enterText(find.byKey(const Key('number')), '024');
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    final list = find.byKey(const Key('known-numbers'));
    expect(find.text('024 000 0049'), findsOneWidget); // the latest first
    expect(t.getRect(find.byKey(const Key('amount'))).top - amountTop, lessThan(160));

    // The oldest is at the end.
    final oldest = find.text('024 000 0010');
    expect(oldest, findsNothing);
    await t.scrollUntilVisible(
      oldest,
      200,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    await t.tap(oldest);
    await t.pumpAndSettle();
    expect(focused(t, 'amount'), isTrue);
    expect(list, findsNothing);
    expect(find.text('MTN number'), findsOneWidget);

    // Not in the way when the agent goes to the amount early.
    await t.runAsync(() async {
      await t.enterText(find.byKey(const Key('number')), '0240');
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(list, findsOneWidget);
    await tapOn(t, find.byKey(const Key('amount')));
    expect(list, findsNothing);
  });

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

  testWidgets('Continue stays above the open keyboard; the money page has its three tabs, no Airtime', (t) async {
    await openForm(t);
    t.view.viewInsets = const FakeViewPadding(bottom: 900);
    await t.pumpAndSettle();
    expect(find.text('Continue').hitTestable(), findsOneWidget);
    for (final type in [TxnType.cashIn, TxnType.cashOut, TxnType.toAgent]) {
      expect(find.descendant(of: tab(type), matching: find.text(type.label)), findsOneWidget);
    }
    expect(tab(TxnType.airtime), findsNothing);
    await tapOn(t, tab(TxnType.toAgent));
    expect(find.text('Agent number'), findsOneWidget);
  });

  testWidgets('Airtime & data has its own page: Airtime and what the agent added, no money types', (t) async {
    final app = (await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-airtime')));
    expect(find.widgetWithText(AppBar, 'Airtime & data'), findsOneWidget);
    expect(find.text('Airtime'), findsOneWidget); // a heading: nothing to choose between yet
    expect(tab(TxnType.airtime), findsNothing);
    await tapOn(t, find.byType(BackButton));

    app.setShortcut(app.readyMade.firstWhere((r) => r.type == TxnType.midnightBundle), true);
    await t.pumpAndSettle();
    await tapOn(t, find.byKey(const Key('home-airtime')));
    expect(tab(TxnType.airtime), findsOneWidget);
    expect(tab(TxnType.midnightBundle), findsOneWidget);
    expect(tab(TxnType.dataBundle), findsNothing); // not added
    for (final type in [TxnType.cashIn, TxnType.cashOut, TxnType.toAgent]) {
      expect(tab(type), findsNothing);
    }
    await tapOn(t, tab(TxnType.midnightBundle));
    await t.enterText(find.byKey(const Key('amount')), '2.50');
    await t.pump();
    expect(text(t, 'amount'), '2.50'); // bundles take decimals

    // Switching keeps the amount but says why it can't go, and it can be deleted.
    await tapOn(t, tab(TxnType.airtime));
    expect(find.text('Airtime is sent in whole cedis, like 5 or 10.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('amount')), '2.5');
    await t.pump();
    expect(text(t, 'amount'), '2.5');
    await t.enterText(find.byKey(const Key('amount')), '2');
    await t.pump();
    expect(find.text('Airtime is sent in whole cedis, like 5 or 10.'), findsNothing);
  });

  testWidgets('the types are boxes, four to a row, and more go on the next row', (t) async {
    final app = (await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs)))!;
    for (final r in app.readyMade) {
      app.setShortcut(r, true);
    }
    await pumpApp(t, app);
    t.view.physicalSize = const Size(320 * 3, 1000 * 3);
    await t.pumpAndSettle();
    await tapOn(t, find.byKey(const Key('shortcut-midnight_bundle')));
    // Airtime and four bundles: Commission has no box, it has no form.
    expect(find.byKey(const Key('type-commission')), findsNothing);
    final first = t.getRect(tab(TxnType.airtime));
    final fifth = t.getRect(tab(TxnType.midnightBundleAirtime));
    expect(t.getRect(tab(TxnType.midnightBundle)).top, first.top);
    expect(fifth.top, greaterThan(first.bottom));
    expect(fifth.left, first.left);
    expect(fifth.width, first.width);
    for (final type in [TxnType.airtime, TxnType.midnightBundleAirtime]) {
      expect(t.getRect(tab(type)).right, lessThanOrEqualTo(320));
    }
    expect(find.text('Midnight'), findsNWidgets(2));
    await tapOn(t, tab(TxnType.midnightBundleAirtime));
    expect(
      t
          .widget<Semantics>(
            find.ancestor(of: tab(TxnType.midnightBundleAirtime), matching: find.byType(Semantics)).first,
          )
          .properties
          .selected,
      isTrue,
    );
  });

  testWidgets('the money page has three boxes sharing the row', (t) async {
    await openForm(t);
    final inRect = t.getRect(tab(TxnType.cashIn));
    final agentRect = t.getRect(tab(TxnType.toAgent));
    expect(agentRect.top, inRect.top);
    expect(agentRect.width, inRect.width);
    expect(inRect.height, 64);
  });

  testWidgets('airtime takes no decimals: only digits go in', (t) async {
    final app = (await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-airtime')));
    final field = t.widget<TextField>(find.byKey(const Key('amount')));
    expect(field.keyboardType, const TextInputType.numberWithOptions());
    await t.enterText(find.byKey(const Key('amount')), '5');
    await t.enterText(find.byKey(const Key('amount')), '5.');
    await t.pump();
    expect(text(t, 'amount'), '5');
    // Pasted: refused whole, never turned into 1050.
    await t.enterText(find.byKey(const Key('amount')), '10.50');
    await t.pump();
    expect(text(t, 'amount'), '5');
  });

  testWidgets('only To agent has the reference: no special characters, 30 at most', (t) async {
    await openForm(t);
    expect(find.byKey(const Key('reference')), findsNothing);
    await tapOn(t, tab(TxnType.toAgent));
    expect(find.text('Reference'), findsOneWidget);
    await t.enterText(find.byKey(const Key('reference')), 'Kofi #shop! 12');
    await t.pump();
    expect(text(t, 'reference'), 'Kofi shop 12');
    await t.enterText(find.byKey(const Key('reference')), 'A' * 40);
    await t.pump();
    expect(text(t, 'reference').length, 30);
    await tapOn(t, tab(TxnType.cashIn));
    expect(find.byKey(const Key('reference')), findsNothing);
  });

  testWidgets('To agent without a reference: Continue asks for it and focuses the field', (t) async {
    const ask = 'Type a reference to continue.';
    await openForm(t);
    await tapOn(t, tab(TxnType.toAgent));
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.enterText(find.byKey(const Key('amount')), '100');
    await t.pump();
    expect(find.text(ask), findsNothing);
    expect(focused(t, 'reference'), isFalse);

    await tapOn(t, find.text('Continue'));
    expect(find.byType(RunPage), findsNothing);
    expect(find.text(ask), findsOneWidget);
    expect(focused(t, 'reference'), isTrue);

    // Spaces are not a reference; the tick key asks too and stays in the field.
    await t.enterText(find.byKey(const Key('reference')), '   ');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.byType(RunPage), findsNothing);
    expect(find.text(ask), findsOneWidget);
    expect(focused(t, 'reference'), isTrue);

    // Asked again with the keyboard closed: it opens again.
    t.testTextInput.hide();
    await tapOn(t, find.text('Continue'));
    expect(t.testTextInput.isVisible, isTrue);

    await t.enterText(find.byKey(const Key('reference')), 'INV 204');
    await t.pump();
    expect(find.text(ask), findsNothing);
    await tapOn(t, find.text('Continue'));
    expect(find.byType(RunPage), findsOneWidget);
    await cancelRun(t);
    expect(text(t, 'reference'), 'INV 204');
  });
}
