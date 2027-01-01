import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/ready_made.dart';
import 'package:pay_buddy/core/rules.dart';
import 'package:pay_buddy/ui/form/txn_form_page.dart';
import 'package:pay_buddy/ui/run/run_page.dart';

import 'fakes.dart';

void main() {
  test('an amount at or above the limit reaches it; no limit never does', () {
    expect(reachesLimit(10000, 10000), isTrue);
    expect(reachesLimit(10001, 10000), isTrue);
    expect(reachesLimit(9999, 10000), isFalse);
    expect(reachesLimit(999999, null), isFalse);
  });

  testWidgets('money limit: note on the form, alert on Continue, agent can change or go on', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: {...readyPrefs, 'limit_money': 10000}));
    await pumpApp(t, app!);
    await tapOn(t, find.byKey(const Key('home-cashin')));
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.enterText(find.byKey(const Key('amount')), '200');
    await t.pump();
    expect(find.text('At or above your limit of GH₵ 100.00. Check the amount.'), findsOneWidget);

    await tapOn(t, find.text('Continue'));
    expect(find.text('Over your limit'), findsOneWidget);
    expect(find.textContaining('GH₵ 200.00 is at or above your money limit of GH₵ 100.00'), findsOneWidget);
    await tapOn(t, find.text('Change amount'));
    expect(find.byType(TxnFormPage), findsOneWidget);
    expect(find.byType(RunPage), findsNothing);

    await tapOn(t, find.text('Continue'));
    await tapOn(t, find.text('Continue anyway'));
    expect(find.byType(RunPage), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.text('Cancel'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
  });

  testWidgets('the airtime limit does not apply to cash-in', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: {...readyPrefs, 'limit_airtime': 5000}));
    await pumpApp(t, app!);
    await tapOn(t, find.byKey(const Key('home-cashin')));
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.enterText(find.byKey(const Key('amount')), '200');
    await t.pump();
    expect(find.textContaining('your limit'), findsNothing);
    expect(app.limitFor(TxnType.airtime), 5000);
  });

  testWidgets('the airtime limit covers everything under Airtime & data', (t) async {
    final app = await t.runAsync(
      () => makeApp(
        readyPhone(),
        prefs: {
          ...readyPrefs,
          'limit_airtime': 200,
          'limit_money': 1000000,
          'shortcuts': [for (final r in kReadyMade.where((r) => !r.type!.isCheck)) r.id],
        },
      ),
    );
    await pumpApp(t, app!);
    // Checks (Check commission) move no money, so no limit applies.
    for (final r in kReadyMade.where((r) => !r.type!.isCheck)) {
      expect(app.limitFor(r.type!), 200, reason: r.name);
      await tapOn(t, find.byKey(Key('shortcut-${r.id}')));
      await t.enterText(find.byKey(const Key('number')), '0241234567');
      await t.enterText(find.byKey(const Key('amount')), '2.50');
      await t.pump();
      await tapOn(t, find.text('Continue'));
      expect(find.byKey(const Key('limit-alert')), findsOneWidget, reason: r.name);
      expect(find.textContaining('your airtime limit of GH₵ 2.00'), findsOneWidget);
      expect(find.text('Continue anyway'), findsOneWidget); // warns, never blocks
      await tapOn(t, find.text('Change amount'));
      Navigator.of(t.element(find.byType(TxnFormPage))).pop();
      await t.pumpAndSettle();
    }
  });

  testWidgets('Settings: change a limit; it cannot be turned off', (t) async {
    final app = await t.runAsync(() => makeApp(readyPhone(), prefs: readyPrefs));
    await pumpApp(t, app!);
    await tapOn(t, find.text('Settings'));
    await tapOn(t, find.text('Limits'));
    expect(find.text('Money limit'), findsOneWidget);
    expect(find.text('Airtime and all data bundles'), findsOneWidget);
    await tapOn(t, find.text('Airtime limit'));
    await t.enterText(find.byKey(const Key('limit-amount')), '100');
    await tapOn(t, find.text('Save'));
    expect(app.settings.airtimeLimit, 10000);
    expect(find.text('GH₵ 100.00'), findsOneWidget);

    await tapOn(t, find.text('Airtime limit'));
    expect(find.text('Turn off'), findsNothing);
    await t.enterText(find.byKey(const Key('limit-amount')), '0');
    await tapOn(t, find.text('Save'));
    expect(find.textContaining('Type an amount'), findsOneWidget);
    expect(app.settings.airtimeLimit, 10000);
  });
}
