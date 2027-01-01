import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/flow_script.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/result_parser.dart';
import 'package:pay_buddy/core/rules.dart';

void main() {
  group('ResultParser', () {
    const p = ResultParser();

    test("reads MTN's cash-in message with the flow's own success words", () {
      const msg = 'Receive Cash In made from BENNYFAUST ENTERPRISE for GHS 1.00 to 233595667189.';
      final r = p.parse(msg, type: TxnType.cashIn, success: const ['Receive Cash In made from']);
      expect(r.status, TxnStatus.done);
      expect(r.amount, 100);
      expect(p.parse(msg, type: TxnType.cashIn).status, TxnStatus.needsCheck);
    });

    test("reads MTN's balance message, using the current balance", () {
      final r = p.parse('Current Balance: GHS 4,776.03, Available Balance: GHS 4,770.00', type: TxnType.balance);
      expect(r.status, TxnStatus.done);
      expect(r.balance, 477603);
      expect(
        p.parse('Current Balance: GHS 4,776.03, Available Balance: GHS 4,776.03', type: TxnType.balance).balance,
        477603,
      );
    });

    test("reads MTN's airtime message: amount and TransactionID", () {
      const msg =
          'Airtime payment made for GHS 1.00 to 233248704080. Bonus value for receiving number GHS 0.0. '
          'TransactionID: 96359700231. MTN Re-charge\n# for next';
      final r = p.parse(msg, type: TxnType.airtime, success: const ['Airtime payment made for']);
      expect(r.status, TxnStatus.done);
      expect(r.amount, 100);
      expect(r.txnId, '96359700231');
    });

    test('only MTN\'s own success words make a transaction done (Ben, 30 Dec)', () {
      const ok = ['Receive Cash In made from'];
      // General success words, or an ID with a balance, are not enough.
      final r = p.parse(
        'Cash In of GHS 200.00 to AMA MENSAH successful. Transaction ID: 7412369852. '
        'Your new balance: GHS 4,050.00.',
        type: TxnType.cashIn,
        success: ok,
      );
      expect(r.status, TxnStatus.needsCheck);
      expect(r.balance, 405000); // MTN's balance is still read
      // A success message whose reference or name holds a failure word is still done.
      final ref = p.parse(
        'Payment made for GHS 100.00 to 233247371267. Current Balance: GHS 4,376.03,Available Balance: '
        'GHS 4,376.03 Reference: failed error. Transaction ID: 96376401624',
        type: TxnType.toAgent,
        success: const ['Payment made for'],
      );
      expect(ref.status, TxnStatus.done);
      expect(ref.balance, 437603);
      expect(
        p.parse('Your request has been received and completed', type: TxnType.airtime).status,
        TxnStatus.needsCheck,
      );
    });

    test('after the PIN a failure message is a check, not a failure; checks still fail', () {
      for (final type in [TxnType.cashIn, TxnType.toAgent, TxnType.airtime, TxnType.cashOut]) {
        expect(
          p
              .parse('Transaction failed. Invalid PIN. You have 2 attempts left.', type: type, success: const ['x y z'])
              .status,
          TxnStatus.needsCheck,
        );
      }
      expect(p.parse('Insufficient balance', type: TxnType.cashIn).status, TxnStatus.needsCheck);
      final wrong = p.parse('Wrong PIN', type: TxnType.balance);
      expect(wrong.status, TxnStatus.failed);
      expect(wrong.reason, 'wrong PIN');
    });

    test('unclear messages need a check', () {
      expect(p.parse('', type: TxnType.cashIn).status, TxnStatus.needsCheck);
      expect(
        p.parse('Your request is being processed. You will receive an SMS.', type: TxnType.cashIn).status,
        TxnStatus.needsCheck,
      );
    });

    test('reads a balance', () {
      final r = p.parse('Current Balance: GHS 4,650.00. Available Balance: GHS 4,650.00', type: TxnType.balance);
      expect(r.status, TxnStatus.done);
      expect(r.balance, 465000);
    });

    test('reads the airtime left from *124#, and never as the float', () {
      const msg = 'Your a/c is GHC3.48,SMS: 3229Units,J4u:0.00GHC,BOR a/c 0.00GHC'; // Ben's photo, 31 Dec
      final r = p.parse(msg, type: TxnType.airtimeLeft);
      expect(r.status, TxnStatus.done);
      expect(r.amount, 348);
      expect(r.balance, isNull);
      expect(p.parse('Your a/c is GHC1,203.50,SMS: 0Units', type: TxnType.airtimeLeft).amount, 120350);
      expect(p.parse('Your a/c is GHC20,SMS: 5Units', type: TxnType.airtimeLeft).amount, 2000);
      expect(p.parse('Service unavailable', type: TxnType.airtimeLeft).status, TxnStatus.needsCheck);
    });

    test('reads the commission, with MTN\'s doubled GHS, and never as the float', () {
      const msg = 'Current Commission Balance: GHS GHS 83.08, Available Commission Balance: GHS 83.08';
      final r = p.parse(msg, type: TxnType.commission);
      expect(r.status, TxnStatus.done);
      expect(r.amount, 8308);
      expect(r.balance, isNull);
      expect(p.availableCommission(msg), 8308);
      expect(p.parse('Wrong PIN', type: TxnType.commission).status, TxnStatus.failed);
      expect(p.parse('Something else', type: TxnType.commission).status, TxnStatus.needsCheck);
    });

    test('a doubled GHS in a balance reply still reads', () {
      expect(p.parse('Current Balance: GHS GHS 4,650.00', type: TxnType.balance).balance, 465000);
    });
  });

  test('a flow ends either at the PIN pause or at an ends step, never both', () {
    final bundle = FlowScript.parse(File('assets/flows/data_bundle.json').readAsStringSync());
    expect(bundle.steps.last.ends, isTrue);
    expect(bundle.steps.any((s) => s.pause), isFalse);
    expect(FlowScript.parse(bundle.encode()).steps.last.ends, isTrue);
    expect(() => FlowStep(label: 'x', expect: const ['y'], pause: true, ends: true), throwsFormatException);
  });

  group('rules', () {
    test('numbers', () {
      expect(normalizeNumber('+233 24 123 4567'), '0241234567');
      expect(normalizeNumber('241234567'), '0241234567');
      expect(formatNumber('0241234567'), '024 123 4567');
      expect(maskNumber('0241234567'), '024 *** 4567');
      expect(checkNumber('0241234567', kDefaultMtnPrefixes), NumberCheck.mtn);
      expect(checkNumber('0207654321', kDefaultMtnPrefixes), NumberCheck.otherPrefix);
      expect(checkNumber('02412', kDefaultMtnPrefixes), NumberCheck.invalid);
    });

    test('amounts', () {
      expect(parseAmount('200'), 20000);
      expect(parseAmount('1,200.5'), 120050);
      expect(parseAmount('0'), isNull);
      expect(parseAmount('2.345'), isNull);
      expect(amountForUssd(20000), '200');
      expect(amountForUssd(120050), '1200.50');
      expect(formatCedis(425000), 'GH₵ 4,250.00');
      expect(formatCedisShort(320000), '₵3,200');
    });

    test('agent payment reference: typed and tidied, or nothing', () {
      expect(cleanReference(null), isNull);
      expect(cleanReference('   '), isNull);
      expect(cleanReference(' INV  204 '), 'INV 204');
      expect(cleanReference(''), isNull);
      expect(cleanReference('Kofi shop'), 'Kofi shop');
    });

    test('an amount over the float is noticed', () {
      expect(cashInExceedsFloat(500000, 425000), isTrue);
      expect(cashInExceedsFloat(20000, 425000), isFalse);
      expect(cashInExceedsFloat(20000, null), isFalse);
    });
  });

  group('flow scripts', () {
    test('built-in scripts load and end with the pause step', () {
      for (final id in [
        'cash_in',
        'cash_out',
        'airtime',
        'to_agent',
        'balance',
        'commission',
        'airtime_left',
        'data_bundle',
        'midnight_bundle',
        'midnight_bundle_fixed',
        'data_bundle_airtime',
        'midnight_bundle_airtime',
        'midnight_bundle_airtime_fixed',
      ]) {
        final s = FlowScript.parse(File('assets/flows/$id.json').readAsStringSync());
        expect(s.id, id);
        expect(s.steps.last.pause || s.steps.last.ends, isTrue);
        expect(FlowScript.parse(s.encode()).steps.length, s.steps.length);
      }
    });

    test('a script that types after the pause is refused', () {
      expect(
        () => FlowScript.fromJson({
          'id': 'x',
          'name': 'x',
          'dial': '*171#',
          'steps': [
            {'expect': 'PIN', 'pause': true},
            {'expect': 'more', 'reply': '1'},
          ],
        }),
        throwsFormatException,
      );
    });

    test('cash-in is the real MTN sequence of fixed replies', () {
      final s = FlowScript.parse(File('assets/flows/cash_in.json').readAsStringSync());
      expect(s.placeholder, isFalse);
      expect(s.steps.map((x) => x.reply), ['3', '1', '{number}', '{number}', '{amount}', null]);
      expect(s.steps[0].actionText, 'Send 3');
      expect(s.steps[2].actionText, 'Send the customer number');
      expect(s.success, ['Receive Cash In made from']);
    });

    test('cash-out is the real MTN sequence; Waiting for Authorization is pending', () {
      final s = FlowScript.parse(File('assets/flows/cash_out.json').readAsStringSync());
      expect(s.placeholder, isFalse);
      expect(s.steps.map((x) => x.reply), ['2', '1', '{number}', '{number}', '{amount}', null]);
      expect(s.isPending('Waiting for Authorization'), isTrue);
      expect(
        const ResultParser().parse('Waiting for Authorization', type: TxnType.cashOut).status,
        TxnStatus.needsCheck,
      );
    });

    test('a step needs a reply or the pause, not a pick by words', () {
      expect(() => FlowStep.fromJson({'label': 'x', 'expect': 'Cash In', 'choose': 'Cash In'}), throwsFormatException);
    });

    test('customer name', () {
      expect(extractCustomerName('Cash in GHS 200.00 to AMA MENSAH\n0241234567.\nEnter PIN', null), 'AMA MENSAH');
      expect(extractCustomerName('Name: KWAME BOATENG\nEnter PIN', null), 'KWAME BOATENG');
      expect(extractCustomerName('Enter PIN to confirm', null), isNull);
      const mtn =
          'Cashin to BENJAMIN BENNEY 233595667189 for 1 with Reference Cashin To 233595667189. '
          'Fee is GHS 0.00. Enter MM PIN or 2 to cancel.';
      final pattern = FlowScript.parse(File('assets/flows/cash_in.json').readAsStringSync()).steps.last.namePattern;
      expect(extractCustomerName(mtn, pattern), 'BENJAMIN BENNEY');
    });
  });
}
