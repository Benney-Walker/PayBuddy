import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/ready_made.dart';
import 'package:pay_buddy/core/txn_repository.dart';
import 'package:pay_buddy/core/ussd_engine.dart';
import 'package:pay_buddy/state/app_state.dart';
import 'package:pay_buddy/state/txn_run.dart';
import 'package:pay_buddy/ui/result/result_page.dart';
import 'package:pay_buddy/ui/run/run_page.dart';

import 'fakes.dart';

void main() {
  Future<(FakePhone, dynamic)> startCashIn(WidgetTester t) async {
    final phone = readyPhone();
    final app = await t.runAsync(() => makeApp(phone, prefs: readyPrefs));
    await pumpApp(t, app!);
    await tapOn(t, find.byKey(const Key('home-cashin')));
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.enterText(find.byKey(const Key('amount')), '200');
    await t.pump();
    await tapOn(t, find.text('Continue'));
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
    expect(find.text('Step 1 of 7'), findsOneWidget);
    expect(find.text("Please don't tap the screen"), findsOneWidget);

    await show(t, d, 'MainMenuAgent\n1) Pay To\n2) Cash Out\n3) Cash In');
    await show(t, d, 'Cash In\n1) Mobile Money User\n2) Money Transfer\n0) Back');
    await show(t, d, 'Enter mobile number');
    expect(find.text('Step 4 of 7'), findsOneWidget);
    await show(t, d, 'Repeat mobile number');
    await show(t, d, 'Enter amount');
    await show(
      t,
      d,
      'Cashin to AMA MENSAH 233241234567 for 200 with Reference Cashin To 233241234567. Fee is GHS 0.00. Enter MM PIN or 2 to cancel.',
    );
    expect(d.replies, ['3', '1', '0241234567', '0241234567', '200']);
    expect(find.text('Your turn: check the name, then enter your PIN'), findsOneWidget);
    expect(find.text('AMA MENSAH'), findsOneWidget);
    expect(find.text('024 123 4567 · GH₵ 200.00'), findsOneWidget);

    d.closed();
    await t.pump();
    expect(find.text("Waiting for the network's answer…"), findsOneWidget);

    await t.runAsync(() async {
      d.show(
        'Receive Cash In made from BENNYFAUST ENTERPRISE for GHS 200.00 to 233241234567. '
        'Current Balance: GHS 4,050.00. Transaction ID: 7412369852.',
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
    expect(find.text('Cash-in successful'), findsOneWidget);
    expect(find.text('GH₵ 200.00'), findsOneWidget);
    expect(find.text('Cash-in to Ama Mensah · 024 123 4567'), findsOneWidget);
    expect(find.text('7412369852'), findsOneWidget);
    expect(find.text('GH₵ 4,050.00'), findsOneWidget);
    await tapOn(t, find.text('Done'));
    expect(find.text('Money balance'), findsOneWidget); // back on Home
  });

  Future<void> finishWith(WidgetTester t, FakeUssd d, String last) async {
    await show(t, d, 'MainMenuAgent\n3) Cash In');
    await show(t, d, 'Cash In\n1) Mobile Money User');
    await show(t, d, 'Enter mobile number');
    await show(t, d, 'Repeat mobile number');
    await show(t, d, 'Enter amount');
    await show(
      t,
      d,
      'Cashin to AMA MENSAH 233241234567 for 200 with Reference Cashin To 233241234567. Fee is GHS 0.00. Enter MM PIN or 2 to cancel.',
    );
    d.closed();
    await t.runAsync(() async {
      d.show(last, input: false);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
  }

  testWidgets('after the PIN, even a failure message is Needs check: the agent decides (Ben, 30 Dec)', (t) async {
    final (phone, app) = await startCashIn(t);
    final before = app.float;
    await finishWith(t, phone.lastDriver!, 'Transaction failed. Invalid PIN. You have 2 attempts left.');
    expect(find.text('Result not confirmed'), findsOneWidget);
    expect(find.textContaining('No money moved'), findsNothing);
    expect(find.text('Transaction failed. Invalid PIN. You have 2 attempts left.'), findsOneWidget); // raw message
    expect(app.float, before);
    await tapOn(t, find.text('It failed'));
    final saved = (await t.runAsync(() => app.repo.list(const TxnQuery())))!.single;
    expect(saved.status, TxnStatus.failed);
    expect(app.float, before);
  });

  testWidgets('unreadable result needs a check until the agent settles it', (t) async {
    final (phone, app) = await startCashIn(t);
    await finishWith(t, phone.lastDriver!, 'Your request is being processed.');
    expect(find.text('Result not confirmed'), findsOneWidget);
    expect(find.text('Needs check'), findsOneWidget);
    await t.ensureVisible(find.text('It went through'));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(find.text('It went through'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(find.text('Cash-in successful'), findsOneWidget);
    expect((await t.runAsync(() => app.repo.list()))!.single.status, TxnStatus.done);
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
    await show(t, d, 'MainMenuAgent\n3) Cash In');
    await show(t, d, 'Cash In\n1) Mobile Money User');
    await show(t, d, 'Enter mobile number');
    await show(t, d, 'Repeat mobile number');
    await show(t, d, 'Enter amount');
    await show(
      t,
      d,
      'Cashin to AMA MENSAH 233241234567 for 200 with Reference Cashin To 233241234567. Fee is GHS 0.00. Enter MM PIN or 2 to cancel.',
    );
    await t.runAsync(() async {
      await t.tap(find.text('Cancel'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('New transaction'), findsOneWidget);
    expect((await t.runAsync(() => app.repo.list()))!, isEmpty);
  });

  testWidgets("Cancel on the phone's PIN pop-up goes back to the form, nothing saved", (t) async {
    final (phone, app) = await startCashIn(t);
    final d = phone.lastDriver!;
    await show(t, d, 'MainMenuAgent\n3) Cash In');
    await show(t, d, 'Cash In\n1) Mobile Money User');
    await show(t, d, 'Enter mobile number');
    await show(t, d, 'Repeat mobile number');
    await show(t, d, 'Enter amount');
    await show(
      t,
      d,
      'Cashin to AMA MENSAH 233241234567 for 200 with Reference Cashin To 233241234567. Fee is GHS 0.00. Enter MM PIN or 2 to cancel.',
    );
    await t.runAsync(() async {
      d.closed(cancelled: true);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('New transaction'), findsOneWidget);
    expect((await t.runAsync(() => app.repo.list()))!, isEmpty);
  });

  testWidgets('network problem before the PIN: nothing saved, the agent can try again', (t) async {
    final (phone, app) = await startCashIn(t);
    final d = phone.lastDriver!;
    await show(t, d, 'Connection problem or invalid MMI code.', input: false);
    await t.pumpAndSettle();
    expect(find.text('Network problem'), findsOneWidget);
    expect(find.textContaining('Nothing was saved'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(await t.runAsync(() => app.repo.list(const TxnQuery())), isEmpty);
  });

  testWidgets('connection lost after the PIN: Needs check, never "no money moved"', (t) async {
    final (phone, app) = await startCashIn(t);
    final d = phone.lastDriver!;
    await show(t, d, 'MainMenuAgent\n1) Pay To\n2) Cash Out\n3) Cash In\n7) My Wallet');
    await show(t, d, 'Cash In\n1) Mobile Money User\n2) Money Transfer');
    await show(t, d, 'Enter mobile number');
    await show(t, d, 'Repeat mobile number');
    await show(t, d, 'Enter amount');
    await show(
      t,
      d,
      'Cashin to AMA MENSAH 233241234567 for 200 with Reference Cashin. Fee is GHS 0.00. Enter MM PIN or 2 to cancel.',
    );
    await t.runAsync(() async {
      d.closed();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      d.show('Connection problem or invalid MMI code.', input: false);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    final saved = (await t.runAsync(() => app.repo.list(const TxnQuery())))!.first;
    expect(saved.status, TxnStatus.needsCheck);
    expect(saved.note, kLostAfterPinNote);
    expect(find.textContaining('No money moved'), findsNothing);
  });

  testWidgets('waiting for the answer can be closed; it is saved as Needs check', (t) async {
    final (phone, _) = await startCashIn(t);
    final d = phone.lastDriver!;
    await show(t, d, 'MainMenuAgent\n3) Cash In');
    await show(t, d, 'Cash In\n1) Mobile Money User');
    await show(t, d, 'Enter mobile number');
    await show(t, d, 'Repeat mobile number');
    await show(t, d, 'Enter amount');
    await show(
      t,
      d,
      'Cashin to AMA MENSAH 233241234567 for 200 with Reference Cashin To 233241234567. Fee is GHS 0.00. Enter MM PIN or 2 to cancel.',
    );
    d.closed();
    await t.pump();
    expect(find.text("Waiting for the network's answer…"), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.text('Close'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('Result not confirmed'), findsOneWidget);
  });

  testWidgets('balance check: real MTN screens, PIN hand-off, float updated', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-balance')));
    final d = phone.lastDriver!;
    await show(t, d, 'MainMenuAgent\n1) Pay To\n2) Cash Out\n3) Cash In\n7) My Wallet');
    await show(t, d, 'My Wallet\n1) Check Balance\n2) Commissions\n# for next');
    await show(t, d, 'Fee is GHS 0.00. Enter MM PIN');
    expect(d.replies, ['7', '1']);
    d.closed();
    await t.runAsync(() async {
      d.show('Current Balance: GHS 4,776.03, Available Balance: GHS 4,776.03', input: false);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(app.float, 477603);
    expect(find.text('GH₵ 4,776.03'), findsWidgets);
    expect(find.text('Balance checked'), findsOneWidget);
    // A check is not a transaction: nothing is saved (Ben, 30 Dec).
    expect(await t.runAsync(() => app.repo.byId(1)), isNull);
  });

  testWidgets('balance check without an answer: nothing saved, no mention of History', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    final floatBefore = app.float;
    await tapOn(t, find.byKey(const Key('home-balance')));
    final d = phone.lastDriver!;
    await show(t, d, 'MainMenuAgent\n7) My Wallet');
    await show(t, d, 'My Wallet\n1) Check Balance');
    await show(t, d, 'Fee is GHS 0.00. Enter MM PIN');
    d.closed();
    await t.pump();
    expect(find.text('No answer? Close and try again.'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.text('Close'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('Result not confirmed'), findsOneWidget);
    expect(find.text('Status in History'), findsNothing);
    expect(app.float, floatBefore);
    expect(await t.runAsync(() => app.repo.byId(1)), isNull);
  });

  testWidgets('commission check: real MTN screens, PIN hand-off, float untouched', (t) async {
    final phone = readyPhone();
    // Added from More (Ben, 1 Jan: no longer on the balance card).
    final prefs = {
      ...readyPrefs,
      'shortcuts': ['commission'],
    };
    final app = (await t.runAsync(() => makeApp(phone, prefs: prefs)))!;
    await pumpApp(t, app);
    final floatBefore = app.float;
    await tapOn(t, find.byKey(const Key('shortcut-commission')));
    final d = phone.lastDriver!;
    // Screens as in Ben's photos, 29 Dec.
    await show(
      t,
      d,
      'MainMenuAgent\n1) Pay To\n2) Cash Out\n3) Cash In\n4) Pay Bill\n5) Airtime&Bundles\n6) Financial Services\n7) My Wallet',
    );
    await show(
      t,
      d,
      'My Wallet\n1) Check Balance\n2) Commissions\n3) Statements\n4) Report Fraud\n5) Load E-Fee\n6) MoMoPin\n7) Check Wallet Limits\n8) POS\n9) My Info\n# for next',
    );
    await show(
      t,
      d,
      'Commissions\n1) Check Commission Balance\n2) Transfer Commission to Wallet\n3) View Cash In Commission\n0) Back',
    );
    await show(t, d, 'Enter MM PIN');
    expect(d.replies, ['7', '2', '1']);
    expect(find.text('Your turn: enter your PIN'), findsOneWidget);
    d.closed();
    await t.runAsync(() async {
      d.show('Current Commission Balance: GHS GHS 83.08, Available Commission Balance: GHS 83.08', input: false);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('Commission checked'), findsOneWidget);
    expect(find.text('GH₵ 83.08'), findsWidgets);
    expect(app.float, floatBefore); // the Home balance is not the commission
    expect(await t.runAsync(() => app.repo.byId(1)), isNull); // not a transaction
  });

  testWidgets('airtime check: *124# answers at once, no PIN, back on Home with the airtime left', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    final floatBefore = app.float;
    await t.tap(find.byKey(const Key('home-airtime-left')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final d = phone.lastDriver!;
    expect(d.dialled, '*124#');
    await t.runAsync(() async {
      d.show('Your a/c is GHC3.48,SMS: 3229Units,J4u:0.00GHC,BOR a/c 0.00GHC', input: false);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(d.dismissed, 1); // OK pressed for the agent
    expect(d.replies, isEmpty);
    expect(app.airtimeLeft, 348);
    expect(app.float, floatBefore);
    expect(find.text('Low'), findsOneWidget);
    expect(find.text('Airtime balance: GH₵ 3.48'), findsOneWidget);
    expect(await t.runAsync(() => app.repo.list(const TxnQuery())), isEmpty); // not in History
    expect(find.byKey(const Key('home-cashin')), findsOneWidget);
  });

  for (final (message, title, reason) in [
    ('Connection problem or invalid MMI code.', 'Network problem', "couldn't reach MTN"),
    ('Service not available', 'Stopped at step 1', 'The network said: Service not available'),
  ]) {
    testWidgets('airtime check: "$message" keeps the old amount', (t) async {
      final phone = readyPhone();
      final app = (await t.runAsync(() => makeApp(phone, prefs: {...readyPrefs, 'airtime_left': 3850})))!;
      await pumpApp(t, app);
      await t.tap(find.byKey(const Key('home-airtime-left')));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.runAsync(() async {
        phone.lastDriver!.show(message, input: false);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.textContaining(reason), findsWidgets);
      expect(find.textContaining('no money moved'), findsNothing);
      expect(app.airtimeLeft, 3850);
    });
  }

  testWidgets('data bundle: *138# screens from Ben, then MTN\'s own Mobile Money prompt is left alone', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    final floatBefore = app.float;
    await tapOn(t, find.byKey(const Key('home-more')));
    await tapOn(t, find.byKey(const Key('ready-data_bundle')));
    await tapOn(t, find.byType(BackButton));
    await tapOn(t, find.byKey(const Key('shortcut-data_bundle')));
    expect(find.byKey(const Key('type-data_bundle')), findsOneWidget); // its box, beside Airtime
    expect(find.byKey(const Key('type-cash_in')), findsNothing); // no money types on this page
    await t.enterText(find.byKey(const Key('number')), '0248704080');
    await t.enterText(find.byKey(const Key('amount')), '400');
    await t.pump();
    expect(find.text('Data bundles are GH₵ 0.03 to GH₵ 399.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('amount')), '2');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    final d = phone.lastDriver!;
    expect(d.dialled, '*138#');
    await show(
      t,
      d,
      'Welcome BENJAMIN to the Bundle Portal. Please select an option\n1. Data Bundle\n2. Midnight Bundles\n3. Kokrokoo Bundle\n#. More',
    );
    await show(t, d, 'Select your choice\n1. Buy For Self\n2. Buy For Others');
    await show(t, d, 'Enter Phone Number');
    await show(t, d, 'Repeat  Phone Number');
    await show(
      t,
      d,
      'Select Data Bundle\n1. Buy any amount-Flexi Bundles(GHC 0.03 - 399)\n2. GHC 0.5 (20.73MB)\n3. GHC 1 (41.46MB)\n4. GHC 3 (406.89MB)\n#. More\n0. Back',
    );
    await show(t, d, 'Enter amount to buy preferred bundle');
    await show(
      t,
      d,
      "You're about to purchase GHC2.0 Data Bundle of 99.32MB.\nChoose a payment mode:\n1. Airtime\n2. Mobile Money",
    );
    expect(d.replies, ['1', '2', '0248704080', '0248704080', '1', '2', '2']);
    await t.runAsync(() async {
      d.show('Thank you for your request with MTN. You will receive a Mobile Money prompt soon.', input: false);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    // The app let go of the phone before MTN's PIN prompt: it never types there.
    expect(d.ended, isTrue);
    // Back to normal straight away (Ben, 29 Dec); Home asks later.
    expect(find.text('Request sent. Approve the Mobile Money prompt with your PIN.'), findsOneWidget);
    expect(find.text('Money balance'), findsOneWidget);
    expect(find.byKey(const Key('bundle-check')), findsNothing); // not while the agent is on MTN's prompt
    final saved = (await t.runAsync(() => app.repo.list(const TxnQuery())))!.first;
    expect(saved.type, TxnType.dataBundle);
    expect(saved.status, TxnStatus.needsCheck);
    expect(saved.amount, 200);
    expect(app.float, floatBefore); // only a yes takes it off
  });

  testWidgets('midnight bundle: GH₵ 3 picks the fixed bundle; up to GH₵ 3 only', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-more')));
    await tapOn(t, find.byKey(const Key('ready-midnight_bundle')));
    await tapOn(t, find.byType(BackButton));
    await tapOn(t, find.byKey(const Key('shortcut-midnight_bundle')));
    await t.enterText(find.byKey(const Key('number')), '0248704080');
    await t.enterText(find.byKey(const Key('amount')), '3.5');
    await t.pump();
    expect(find.text('Midnight bundles are up to GH₵ 3.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('amount')), '3');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    final d = phone.lastDriver!;
    expect(d.dialled, '*138#');
    await show(
      t,
      d,
      'Welcome BENJAMIN to the Bundle Portal. Please select an option\n1. Data Bundle\n2. Midnight Bundles',
    );
    await show(
      t,
      d,
      'This bundle can only be used between the hours of 12am and 5am\n1. Buy For Self\n2. Buy For Others',
    );
    await show(t, d, 'Enter Phone Number');
    await show(t, d, 'Repeat  Phone Number');
    await show(
      t,
      d,
      "Y'ello, this bundle can only be used between the hours of 12am and 5am.\n1. Buy any amount(Flexi)\n2. GHC3 (8.48 GB)\n0. Back",
    );
    await show(
      t,
      d,
      "You're about to purchase GHC 3 Midnight Bundle of 8.48 GB.\nChoose a payment mode:\n1. Airtime\n2. Mobile Money",
    );
    expect(d.replies, ['2', '2', '0248704080', '0248704080', '2', '2']);
    await t.runAsync(() async {
      d.show('Thank you for your request with MTN. You will receive a Mobile Money prompt soon.', input: false);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('Request sent. Approve the Mobile Money prompt with your PIN.'), findsOneWidget);
    final saved = (await t.runAsync(() => app.repo.list(const TxnQuery())))!.first;
    expect(saved.type, TxnType.midnightBundle);
    expect(saved.status, TxnStatus.needsCheck);
    expect(saved.amount, 300);
    expect(app.openBundles.map((r) => r.id), [saved.id]); // Home will ask about it
  });

  testWidgets('bundle with too little MoMo: the app cancels MTN\'s airtime offer and nothing is owed', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    final floatBefore = app.float;
    await tapOn(t, find.byKey(const Key('home-more')));
    await tapOn(t, find.byKey(const Key('ready-midnight_bundle')));
    await tapOn(t, find.byType(BackButton));
    await tapOn(t, find.byKey(const Key('shortcut-midnight_bundle')));
    await t.enterText(find.byKey(const Key('number')), '0248704080');
    await t.enterText(find.byKey(const Key('amount')), '2');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    final d = phone.lastDriver!;
    await show(
      t,
      d,
      'Welcome BENJAMIN to the Bundle Portal. Please select an option\n1. Data Bundle\n2. Midnight Bundles',
    );
    await show(
      t,
      d,
      'This bundle can only be used between the hours of 12am and 5am\n1. Buy For Self\n2. Buy For Others',
    );
    await show(t, d, 'Enter Phone Number');
    await show(t, d, 'Repeat  Phone Number');
    await show(
      t,
      d,
      "Y'ello, this bundle can only be used between the hours of 12am and 5am.\n1. Buy any amount(Flexi)\n2. GHC3 (8.48 GB)\n0. Back",
    );
    await show(t, d, 'Enter amount to buy your preferred bundle (GHC 0 - 2.99)');
    await show(
      t,
      d,
      "You're about to purchase GHC2.0 Midnight Bundle of 4.02GB.\nChoose a payment mode:\n1. Airtime\n2. Mobile Money",
    );
    await show(
      t,
      d,
      'Your Momo balance is insufficient to buy this bundle press 1 to pay with Airtime.\n1. Airtime\n0. Cancel',
    );
    await t.pumpAndSettle();
    expect(d.replies, ['2', '2', '0248704080', '0248704080', '1', '2', '2']); // never "1" for Airtime
    expect(find.textContaining('Your Mobile Money balance is too low'), findsWidgets);
    final saved = (await t.runAsync(() => app.repo.list(const TxnQuery())))!.first;
    expect(saved.status, TxnStatus.failed);
    expect(app.float, floatBefore);
    expect(app.openBundles, isEmpty); // nothing to ask about
  });

  testWidgets('bundle paid by airtime: more than the float is fine, and the float never moves', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(
      () => makeApp(
        phone,
        prefs: {
          ...readyPrefs,
          'shortcuts': ['data_bundle_airtime'],
        },
        readyMade: const [
          ReadyMade(id: 'data_bundle_airtime', name: 'Data', about: '', type: TxnType.dataBundleAirtime),
        ],
      ),
    ))!;
    app.settings.setFloat(100, DateTime(2026, 12, 30));
    await pumpApp(t, app);
    await t.scrollUntilVisible(
      find.byKey(const Key('shortcut-data_bundle_airtime')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tapOn(t, find.byKey(const Key('shortcut-data_bundle_airtime')));
    await t.enterText(find.byKey(const Key('number')), '0248704080');
    await t.enterText(find.byKey(const Key('amount')), '2');
    await t.pump();
    expect(find.text("Paid with this SIM's airtime. Your MoMo balance stays the same."), findsOneWidget);
    await tapOn(t, find.text('Continue'));
    final d = phone.lastDriver!;
    await show(t, d, 'Bundle Portal\n1. Data Bundle');
    await show(t, d, '1. Buy For Self\n2. Buy For Others');
    await show(t, d, 'Enter Phone Number');
    await show(t, d, 'Repeat  Phone Number');
    await show(t, d, 'Select Data Bundle\n1. Buy any amount');
    await show(t, d, 'Enter amount to buy preferred bundle');
    await show(t, d, 'GHC2.0 Data Bundle\nChoose a payment mode:\n1. Airtime\n2. Mobile Money');
    expect(d.replies.last, '1');
    await t.runAsync(() async {
      // An airtime balance in the message must not become the float.
      d.show('Successful. Current Balance: GHS 7.50', input: false);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text(kAirtimeBundleNote), findsOneWidget);
    expect(app.float, 100);
    expect(app.openBundles.single.type, TxnType.dataBundleAirtime);
    await t.ensureVisible(find.text('It went through'));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(find.text('It went through'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(app.float, 100);
    final saved = (await t.runAsync(() => app.repo.list(const TxnQuery())))!.single;
    expect(saved.status, TxnStatus.done);
    expect(saved.balanceAfter, isNull);
  });

  testWidgets('airtime too low: the agent is told and the run stops (Ben, 31 Dec)', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(
      () => makeApp(
        phone,
        prefs: {
          ...readyPrefs,
          'shortcuts': ['midnight_bundle_airtime'],
        },
      ),
    ))!;
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('shortcut-midnight_bundle_airtime')));
    await t.enterText(find.byKey(const Key('number')), '0241234567');
    await t.enterText(find.byKey(const Key('amount')), '3');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    final d = phone.lastDriver!;
    await show(t, d, 'Bundle Portal\n2. Midnight Bundles');
    await show(t, d, '12am and 5am\n1. Buy For Self\n2. Buy For Others');
    await show(t, d, 'Enter Phone Number');
    await show(t, d, 'Repeat  Phone Number');
    await show(t, d, '1. Buy any amount(Flexi)\n2. GHC3 (8.48 GB)');
    await show(t, d, 'GHC 3 Midnight Bundle\nChoose a payment mode:\n1. Airtime\n2. Mobile Money');
    final typed = [...d.replies];
    await show(
      t,
      d,
      'Your Airtime balance is insufficient to buy this bundle press 1 to pay with Mobile Money\n1. Mobile Money\n0. Cancel',
    );
    await t.pumpAndSettle();
    expect(d.replies, typed); // never "1" for Mobile Money
    expect(d.dismissed, greaterThan(0));
    expect(find.text('Airtime too low'), findsOneWidget);
    expect(find.text(kAirtimeTooLowReason), findsOneWidget);
    expect(find.textContaining('PIN'), findsNothing);
    expect(app.openBundles, isEmpty);
  });

  testWidgets('bundles paid by airtime: done on MTN\'s exact words, nothing left to ask', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    final floatBefore = app.float;
    Future<TxnRecord> buy(TxnType type, List<String> menus, String answer, {int amount = 200}) async {
      late TxnRun run;
      await t.runAsync(() async {
        run = app.start(type, number: '0241234567', amount: amount);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        for (final m in menus) {
          phone.lastDriver!.show(m);
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        phone.lastDriver!.show(answer, input: false);
        await run.saved.future;
      });
      return run.record!;
    }

    const data = [
      'Bundle Portal\n1. Data Bundle',
      '1. Buy For Self\n2. Buy For Others',
      'Enter Phone Number',
      'Repeat  Phone Number',
      'Select Data Bundle\n1. Buy any amount',
      'Enter amount to buy preferred bundle',
      'GHC2.0 Data Bundle\nChoose a payment mode:\n1. Airtime\n2. Mobile Money',
    ];
    const ok =
        "Y'ello AMA! You have purchased GHC 2 Data bundle for 99.32 MB to 233241234567. This bundle does not expire.";
    final done = await buy(TxnType.dataBundleAirtime, data, ok);
    expect(done.status, TxnStatus.done);
    expect(done.balanceAfter, isNull);
    expect(app.float, floatBefore);
    expect(app.openBundles, isEmpty);

    // Any other wording, even a general success word, is for the agent to check.
    final other = await buy(TxnType.dataBundleAirtime, data, 'Successful. Your request was completed.');
    expect(other.status, TxnStatus.needsCheck);
    expect(other.note, kAirtimeBundleNote);

    // The midnight bundle's reply writes the amount differently: "GHc0.4".
    const night = [
      'Bundle Portal\n2. Midnight Bundles',
      '12am and 5am\n1. Buy For Self\n2. Buy For Others',
      'Enter Phone Number',
      'Repeat  Phone Number',
      '1. Buy any amount(Flexi)\n2. GHC3 (8.48 GB)',
      'Enter amount to buy your preferred bundle',
      'GHC2.0 Midnight Bundle\nChoose a payment mode:\n1. Airtime\n2. Mobile Money',
    ];
    const nightOk =
        "Y'ello AMA! You have purchased GHc0.4 Midnight Bundle for 823.72MB to 233241234567. This bundle does not expire.";
    expect((await buy(TxnType.midnightBundleAirtime, night, nightOk, amount: 40)).status, TxnStatus.done);
    expect((await buy(TxnType.midnightBundleAirtime, night, 'Successful.')).status, TxnStatus.needsCheck);
    // GH₵ 3, the fixed bundle: no amount screen.
    final fixed = [...night]..removeAt(5);
    fixed.last = fixed.last.replaceFirst('GHC2.0', 'GHC 3');
    final three = nightOk.replaceFirst('GHc0.4', 'GHC 3');
    expect((await buy(TxnType.midnightBundleAirtime, fixed, three, amount: 300)).status, TxnStatus.done);

    // Airtime too low: failed, with nothing for the agent to check later.
    final openBefore = app.openBundles.length;
    final low = await buy(
      TxnType.dataBundleAirtime,
      data,
      'Your Airtime balance is insufficient to buy this bundle press 1 to pay with Mobile Money\n1. Mobile Money\n0. Cancel',
    );
    expect(low.status, TxnStatus.failed);
    expect(low.note, kAirtimeTooLowReason);
    expect(app.openBundles.length, openBefore);
    expect(app.float, floatBefore);
  });

  testWidgets('Home keeps asking about a data bundle until the agent answers; a yes takes it off the float', (t) async {
    final now = DateTime(2026, 12, 29, 15, 40);
    final app = (await t.runAsync(() async {
      final a = await makeApp(readyPhone(), prefs: readyPrefs, now: now);
      await a.repo.insert(
        TxnRecord(
          type: TxnType.dataBundle,
          status: TxnStatus.needsCheck,
          amount: 200,
          number: '0248704080',
          createdAt: now.subtract(const Duration(minutes: 1)),
          note: kMomoPromptNote,
        ),
      );
      await a.refresh();
      return a;
    }))!;
    await pumpApp(t, app);
    expect(find.text('Did the data bundle go through?'), findsOneWidget);
    await tapOn(t, find.text('Not yet'));
    expect(find.byKey(const Key('bundle-check')), findsNothing);
    expect(app.bundleAskSnoozedUntil, now.add(kBundleAskAgain));

    // Back to the front (or two minutes later): it asks again.
    app.bundleAskSnoozedUntil = null;
    app.notifyListeners();
    await t.pumpAndSettle();
    expect(find.text('Did the data bundle go through?'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.text('It went through'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.byKey(const Key('bundle-check')), findsNothing);
    expect(app.float, 425000 - 200);
    expect(app.openBundles, isEmpty);
  });

  testWidgets('airtime: whole cedis only, one dial, number check, saved with the transaction ID', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-airtime')));
    await t.enterText(find.byKey(const Key('number')), '0248704080');
    await t.enterText(find.byKey(const Key('amount')), '5.50');
    await t.pump();
    expect(find.text('5.50'), findsNothing); // refused: no decimals for airtime
    await t.enterText(find.byKey(const Key('amount')), '5');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    final d = phone.lastDriver!;
    expect(d.dialled, '*171*22*5*0248704080#');
    await show(t, d, 'Send GHS 5 Airtime to 233248704080. Fee is GHS 0.00. Enter MM PIN or 2 to cancel.');
    expect(find.text('Your turn: check the number, then enter your PIN'), findsOneWidget);
    d.closed();
    await t.runAsync(() async {
      d.show(
        'Airtime payment made for GHS 5.00 to 233248704080. Bonus value for receiving number GHS 0.0. '
        'TransactionID: 96359700231. MTN Re-charge\n# for next',
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    final saved = (await t.runAsync(() => app.repo.list()))!.single;
    expect(saved.type, TxnType.airtime);
    expect(saved.status, TxnStatus.done);
    expect(saved.txnId, '96359700231');
    expect(saved.amount, 500);
    expect(find.text('Airtime to 024 870 4080'), findsOneWidget);
  });

  testWidgets('agent to agent: real MTN screens, number check, float from the Current Balance', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-toagent')));
    expect(find.text('Agent number'), findsOneWidget);
    await t.enterText(find.byKey(const Key('number')), '0247371267');
    await t.enterText(find.byKey(const Key('amount')), '100');
    await t.enterText(find.byKey(const Key('reference')), '00');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    final d = phone.lastDriver!;
    expect(d.dialled, '*171#');
    await show(
      t,
      d,
      'MainMenuAgent\n1) Pay To\n2) Cash Out\n3) Cash In\n4) Pay Bill\n5) Airtime&Bundles\n6) Financial Services\n7) My Wallet',
    );
    await show(t, d, 'Pay To\n1) Agent\n2) Merchant\n0) Back');
    await show(t, d, 'Enter mobile number');
    await show(t, d, 'Repeat mobile number');
    await show(t, d, 'Enter amount');
    await show(t, d, 'Enter Reference');
    await show(
      t,
      d,
      'Confirm payment to - 233247371267. for GHS 100 with reference: 00. Fee is GHS 0.00. Enter MM PIN or 2 to cancel.',
    );
    expect(d.replies, ['1', '1', '0247371267', '0247371267', '100', '00']);
    expect(find.text('Your turn: check the number, then enter your PIN'), findsOneWidget);
    expect(find.text('Paying agent'), findsOneWidget);
    d.closed();
    await t.runAsync(() async {
      d.show(
        'Payment made for GHS 100.00 to 233247371267. Current Balance: GHS 4,376.03,Available Balance: '
        'GHS 4,376.03 Reference: 00. Transaction ID: 96376401624',
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    final saved = (await t.runAsync(() => app.repo.list()))!.single;
    expect(saved.type, TxnType.toAgent);
    expect(saved.status, TxnStatus.done);
    expect(saved.txnId, '96376401624');
    expect(saved.amount, 10000);
    expect(saved.reference, '00');
    expect(app.float, 437603);
    expect(find.text('Paid to agent 024 737 1267'), findsOneWidget);
  });

  testWidgets('agent to agent: the reference the agent typed is sent and saved', (t) async {
    final phone = readyPhone();
    final app = (await t.runAsync(() => makeApp(phone, prefs: readyPrefs)))!;
    await pumpApp(t, app);
    await tapOn(t, find.byKey(const Key('home-toagent')));
    await t.enterText(find.byKey(const Key('number')), '0247371267');
    await t.enterText(find.byKey(const Key('amount')), '100');
    await t.enterText(find.byKey(const Key('reference')), ' INV 204 ');
    await t.pump();
    await tapOn(t, find.text('Continue'));
    final d = phone.lastDriver!;
    await show(
      t,
      d,
      'MainMenuAgent\n1) Pay To\n2) Cash Out\n3) Cash In\n4) Pay Bill\n5) Airtime&Bundles\n6) Financial Services\n7) My Wallet',
    );
    await show(t, d, 'Pay To\n1) Agent\n2) Merchant\n0) Back');
    await show(t, d, 'Enter mobile number');
    await show(t, d, 'Repeat mobile number');
    await show(t, d, 'Enter amount');
    await show(t, d, 'Enter Reference');
    await show(
      t,
      d,
      'Confirm payment to - 233247371267. for GHS 100 with reference: INV 204. Fee is GHS 0.00. Enter MM PIN or 2 to cancel.',
    );
    expect(d.replies, ['1', '1', '0247371267', '0247371267', '100', 'INV 204']);
    d.closed();
    await t.runAsync(() async {
      d.show(
        'Payment made for GHS 100.00 to 233247371267. Current Balance: GHS 4,376.03,Available Balance: '
        'GHS 4,376.03 Reference: INV 204. Transaction ID: 96376401624',
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    final saved = (await t.runAsync(() => app.repo.list()))!.single;
    expect(saved.reference, 'INV 204');
  });
}
