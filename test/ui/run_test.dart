import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/ui/result/result_page.dart';
import 'package:pay_buddy/ui/run/run_page.dart';

import 'fakes.dart';

void main() {
  Future<(FakePhone, dynamic)> startCashIn(WidgetTester t) async {
    final phone = readyPhone();
    final app = await t.runAsync(() => makeApp(phone, prefs: readyPrefs));
    await pumpApp(t, app!);
    await tapOn(t, find.text('Cash-in').first);
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.enterText(find.byKey(const Key('amount')), '200');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    await tapOn(t, find.text('Start'));
    return (phone, app);
  }

  Future<void> show(WidgetTester t, FakeUssd d, String text, {bool input = true}) async {
    d.show(text, input: input);
    await t.pump();
    await t.pump();
  }

  testWidgets('steps through the menus, hands over at the name, shows the result', (t) async {
    final (phone, app) = await startCashIn(t);
    final d = phone.lastDriver!;
    expect(d.dialled, '*171#');
    expect(d.slot, 0);
    expect(find.byType(RunPage), findsOneWidget);
    expect(find.text('Step 1 of 6'), findsOneWidget);
    expect(find.text("Please don't tap the screen"), findsOneWidget);

    await show(t, d, 'MTN MoMo\n1. Transfer Money\n2. MoMoPay');
    await show(t, d, 'Transfer Money\n1. MoMo User\n3. Cash In');
    await show(t, d, 'Enter mobile number of the customer');
    expect(find.text('Step 4 of 6'), findsOneWidget);
    await show(t, d, 'Enter amount');
    await show(t, d, 'Cash in GHS 200.00 to AMA MENSAH\n0241234567.\nEnter PIN to confirm:');
    expect(d.replies, ['1', '3', '0241234567', '200']);
    expect(find.text('Your turn: check the name, then enter your PIN'), findsOneWidget);
    expect(find.text('AMA MENSAH'), findsOneWidget);
    expect(find.text('024 123 4567 · GH₵ 200.00'), findsOneWidget);

    d.closed();
    await t.pump();
    expect(find.text("Waiting for the network's answer…"), findsOneWidget);

    await t.runAsync(() async {
      d.show(
        'Cash In of GHS 200.00 to AMA MENSAH successful. Transaction ID: 7412369852. '
        'Your new balance: GHS 4,050.00.',
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.byType(ResultPage), findsOneWidget);
    expect(app.float, 405000);
    final saved = (await t.runAsync(() => app.repo.list()))!.single;
    expect(saved.status, TxnStatus.done);
    expect(saved.txnId, '7412369852');
    expect(saved.customerName, 'AMA MENSAH');
  });

  testWidgets('a wrong menu stops before the PIN with Back to form / Try again', (t) async {
    final (phone, app) = await startCashIn(t);
    final d = phone.lastDriver!;
    await t.runAsync(() async {
      d.show('Welcome\n1. Something else');
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('Stopped at step 1'), findsOneWidget);
    expect(find.textContaining('no money moved'), findsOneWidget);
    expect(d.dismissed, 1);
    await tapOn(t, find.text('Back to form'));
    expect(find.text('024 123 4567'), findsWidgets); // form kept the number
  });

  testWidgets('cancel at the name check goes back to the form, nothing saved', (t) async {
    final (phone, app) = await startCashIn(t);
    final d = phone.lastDriver!;
    await show(t, d, '1. Transfer Money');
    await show(t, d, '3. Cash In');
    await show(t, d, 'Enter number');
    await show(t, d, 'Enter amount');
    await show(t, d, 'Cash in GHS 200.00 to AMA MENSAH. Enter PIN');
    await t.runAsync(() async {
      await t.tap(find.text('Cancel'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('New transaction'), findsOneWidget);
    expect((await t.runAsync(() => app.repo.list()))!, isEmpty);
  });
}
