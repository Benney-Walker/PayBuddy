import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/flow_script.dart';
import 'package:pay_buddy/core/ussd_engine.dart';

import 'fake_driver.dart';

FlowScript load(String id) => FlowScript.parse(File('assets/flows/$id.json').readAsStringSync());

const mainMenu = UssdScreen(text: 'MTN MoMo\n1. Transfer Money\n2. MoMoPay\n3. Airtime\n6. My Wallet', hasInput: true);
const transferMenu = UssdScreen(
  text: 'Transfer Money\n1. MoMo User\n2. Other Networks\n3. Cash In\n4. Cash Out',
  hasInput: true,
);
const askNumber = UssdScreen(text: 'Enter mobile number of the customer', hasInput: true);
const askAmount = UssdScreen(text: 'Enter amount', hasInput: true);
const askPin = UssdScreen(text: 'Cash in GHS 200.00 to AMA MENSAH\n0241234567.\nEnter PIN to confirm:', hasInput: true);

void main() {
  final values = {'number': '0241234567', 'amount': '200'};

  test('cash-in goes through the menus and stops at the PIN', () async {
    final d = FakeDriver(mainMenu, [transferMenu, askNumber, askAmount, askPin]);
    final e = UssdEngine(script: load('cash_in'), driver: d, values: values);
    final states = <EngineState>[];
    e.states.listen(states.add);
    final run = e.run();

    await pumpEventQueue();
    expect(d.dialled, '*171#');
    expect(d.replies, ['1', '3', '0241234567', '200']);
    final h = e.state as EngineHandoff;
    expect(h.customerName, 'AMA MENSAH');
    expect(states.whereType<EngineRunning>().map((s) => s.step), [0, 1, 2, 3, 4]);

    // The agent types the PIN (the app never sees it) and presses Send.
    d.show(const UssdScreen.closed());
    await pumpEventQueue();
    expect(e.state, isA<EngineAwaitingResult>());

    d.show(
      const UssdScreen(
        text:
            'Cash In of GHS 200.00 to AMA MENSAH successful. Transaction ID: 7412369852. '
            'Your new balance: GHS 4,050.00.',
      ),
    );
    final end = await run as EngineFinished;
    expect(end.message, contains('7412369852'));
    expect(end.customerName, 'AMA MENSAH');
    // Nothing typed after the pause step.
    expect(d.replies.length, 4);
    expect(d.ended, isTrue);
  });

  test('redraws of the PIN pop-up while the agent types are ignored', () async {
    final d = FakeDriver(mainMenu, [transferMenu, askNumber, askAmount, askPin]);
    final e = UssdEngine(script: load('cash_in'), driver: d, values: values);
    final run = e.run();
    await pumpEventQueue();
    d.show(askPin);
    d.show(askPin);
    await pumpEventQueue();
    expect(e.state, isA<EngineHandoff>());
    d.show(const UssdScreen(text: 'Transaction failed. Invalid PIN.'));
    expect((await run as EngineFinished).message, contains('Invalid PIN'));
  });

  test('stops instead of guessing when a menu does not match', () async {
    const odd = UssdScreen(text: 'Welcome\n1. Something else\n2. Other', hasInput: true);
    final d = FakeDriver(odd);
    final e = UssdEngine(script: load('cash_in'), driver: d, values: values);
    final end = await e.run() as EngineStopped;
    expect(end.reason, contains('stopped instead of guessing'));
    expect(d.replies, isEmpty);
    expect(d.dismissed, 1);
  });

  test('a network error message stops the flow and says what the network said', () async {
    const err = UssdScreen(text: 'Connection problem or invalid MMI code.');
    final d = FakeDriver(err);
    final end = await UssdEngine(script: load('cash_in'), driver: d, values: values).run() as EngineStopped;
    expect(end.reason, 'The network said: Connection problem or invalid MMI code.');
    expect(end.step, 0);
  });

  test('stops when the network does not answer in time', () {
    fakeAsync((async) {
      final d = FakeDriver(mainMenu, [transferMenu]); // no screen after "3"
      final e = UssdEngine(script: load('cash_in'), driver: d, values: values);
      EngineState? end;
      e.run().then((s) => end = s);
      async.elapse(const Duration(seconds: 29));
      expect(end, isNull);
      async.elapse(const Duration(seconds: 2));
      final s = end as EngineStopped;
      expect(s.reason, 'The network did not answer within 30 seconds.');
      expect(s.step, 2);
    });
  });

  test('no final message after the PIN means the result must be checked', () {
    fakeAsync((async) {
      final d = FakeDriver(mainMenu, [transferMenu, askNumber, askAmount, askPin]);
      final e = UssdEngine(script: load('cash_in'), driver: d, values: values);
      EngineState? end;
      e.run().then((s) => end = s);
      async.flushMicrotasks();
      d.show(const UssdScreen.closed());
      async.elapse(const Duration(minutes: 3, seconds: 1));
      expect((end as EngineFinished).message, '');
    });
  });

  test('the agent can cancel at the name check', () async {
    final d = FakeDriver(mainMenu, [transferMenu, askNumber, askAmount, askPin]);
    final e = UssdEngine(script: load('cash_in'), driver: d, values: values);
    final run = e.run();
    await pumpEventQueue();
    await e.cancel();
    final end = await run as EngineStopped;
    expect(end.byAgent, isTrue);
    expect(d.dismissed, 1);
  });

  test('balance check flow pauses at the PIN with no name', () async {
    const wallet = UssdScreen(text: 'My Wallet\n1. Check Balance\n2. Statement', hasInput: true);
    const pin = UssdScreen(text: 'Enter MM PIN', hasInput: true);
    final d = FakeDriver(mainMenu, [wallet, pin]);
    final e = UssdEngine(script: load('balance'), driver: d, values: const {});
    e.run();
    await pumpEventQueue();
    expect(d.replies, ['6', '1']);
    expect((e.state as EngineHandoff).customerName, isNull);
  });
}
