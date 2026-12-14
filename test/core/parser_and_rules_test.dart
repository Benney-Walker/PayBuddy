import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/flow_script.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/result_parser.dart';
import 'package:pay_buddy/core/rules.dart';

void main() {
  group('ResultParser', () {
    const p = ResultParser();

    test('reads a successful cash-in', () {
      final r = p.parse(
          'Cash In of GHS 200.00 to AMA MENSAH successful. Transaction ID: 7412369852. '
          'Your new balance: GHS 4,050.00.',
          type: TxnType.cashIn);
      expect(r.status, TxnStatus.done);
      expect(r.txnId, '7412369852');
      expect(r.amount, 20000);
      expect(r.balance, 405000);
    });

    test('a failure word wins', () {
      final r = p.parse('Transaction failed. Invalid PIN. You have 2 attempts left.', type: TxnType.cashIn);
      expect(r.status, TxnStatus.failed);
      expect(r.reason, 'wrong PIN');
      expect(p.parse('Payment not successful', type: TxnType.cashOut).status, TxnStatus.failed);
      expect(p.parse('Insufficient balance', type: TxnType.cashIn).reason, 'not enough balance');
    });

    test('unclear messages need a check', () {
      expect(p.parse('', type: TxnType.cashIn).status, TxnStatus.needsCheck);
      expect(p.parse('Your request is being processed. You will receive an SMS.', type: TxnType.cashIn).status,
          TxnStatus.needsCheck);
    });

    test('reads a balance', () {
      final r = p.parse('Current Balance: GHS 4,650.00. Available Balance: GHS 4,650.00', type: TxnType.balance);
      expect(r.status, TxnStatus.done);
      expect(r.balance, 465000);
    });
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

    test('cash-in over float is blocked', () {
      expect(cashInExceedsFloat(500000, 425000), isTrue);
      expect(cashInExceedsFloat(20000, 425000), isFalse);
      expect(cashInExceedsFloat(20000, null), isFalse);
    });

    test('commission', () {
      const r = CommissionRate(percent: 0.5, maxPerTxn: 500);
      expect(r.commissionFor(20000), 100);
      expect(r.commissionFor(500000), 500);
    });
  });

  group('flow scripts', () {
    test('built-in scripts load and end with the pause step', () {
      for (final id in ['cash_in', 'cash_out', 'balance']) {
        final s = FlowScript.parse(File('assets/flows/$id.json').readAsStringSync());
        expect(s.id, id);
        expect(s.steps.last.pause, isTrue);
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
          throwsFormatException);
    });

    test('menu option lookup', () {
      const menu = 'Transfer Money\n1. MoMo User\n2) Other Networks\n3 Cash In\n4. Cash Out';
      expect(findMenuOption(menu, 'cash in'), '3');
      expect(findMenuOption(menu, 'Other Networks'), '2');
      expect(findMenuOption(menu, 'Bank'), isNull);
    });

    test('customer name', () {
      expect(extractCustomerName('Cash in GHS 200.00 to AMA MENSAH\n0241234567.\nEnter PIN', null), 'AMA MENSAH');
      expect(extractCustomerName('Name: KWAME BOATENG\nEnter PIN', null), 'KWAME BOATENG');
      expect(extractCustomerName('Enter PIN to confirm', null), isNull);
    });
  });
}
