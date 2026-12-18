import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/momo_sms.dart';

void main() {
  const p = MomoSmsParser();

  test('airtime payment: amount, new balance, number, Financial Transaction Id', () {
    final s = p.parse(
      'Your payment of GHS 9.00 to MTN AIRTIME has been completed at 2026-12-18 14:40:18. Your new balance: GHS '
      '5279.03. Fee was GHS 0.00 Tax was GHS -. Reference: MTNAIRTIME for 233547865922. Financial Transaction Id: '
      '96374525340. External Transaction Id: 96374525340.Download the MoMo App for a Faster & Easier Experience',
    );
    expect(s.type, TxnType.airtime);
    expect(s.amount, 900);
    expect(s.balance, 527903);
    expect(s.number, '0547865922');
    expect(s.txnId, '96374525340');
  });

  test('cash-in: customer name and Current Balance', () {
    final s = p.parse(
      'Cash In made for GHS 10.00 to PAUL APPIAH. Current Balance: GHS 5288.03 Available Balance: GHS 5288.03. '
      'Financial Transaction Id: 96374148709. TRANSACTION FEE IS 0. Buy airtime',
    );
    expect(s.type, TxnType.cashIn);
    expect(s.amount, 1000);
    expect(s.name, 'PAUL APPIAH');
    expect(s.balance, 528803);
    expect(s.txnId, '96374148709');
  });

  test('cash-out: no colon after Balance, no space after periods', () {
    final s = p.parse(
      'Cash Out made for GHS 500.00 for MICHAEL YEBOAH.Current Balance GHS 5298.03 Available Balance GHS 5298.03.'
      'Financial Transaction ID: 96373983651.Transaction fee is GHS 0.00. Buy airtime',
    );
    expect(s.type, TxnType.cashOut);
    expect(s.amount, 50000);
    expect(s.name, 'MICHAEL YEBOAH');
    expect(s.balance, 529803);
    expect(s.txnId, '96373983651');
  });

  test('payment from another agent, over several lines', () {
    final s = p.parse(
      'Payment received for GHS 10000.00 from HARRY MENSAH\nEBINI TETRETE\nENTERPRISE Current Balance: GHS '
      '10875.53 . Available Balance: GHS 10875.53. Reference: j. Transaction ID: 96314040710. TRANSACTION FEE: 0.00',
    );
    expect(s.type, TxnType.fromAgent);
    expect(s.amount, 1000000);
    expect(s.name, 'HARRY MENSAH EBINI TETRETE ENTERPRISE');
    expect(s.balance, 1087553);
    expect(s.txnId, '96314040710');
  });

  test('payment to another agent; thousands separators are fine', () {
    final s = p.parse(
      'Payment made for GHS 1,100.00 to 233247371267. Current Balance: GHS 4,376.03,Available Balance: '
      'GHS 4,376.03 Reference: 00. Transaction ID: 96376401624',
    );
    expect(s.type, TxnType.toAgent);
    expect(s.amount, 110000);
    expect(s.number, '0247371267');
    expect(s.balance, 437603);
  });

  test('other messages: no type, balance still read when there is one', () {
    final s = p.parse('Dear customer, your Current Balance: GHS 12.50. Thank you.');
    expect(s.type, isNull);
    expect(s.balance, 1250);
    expect(p.parse('Win big with MoMo promo!').balance, isNull);
  });
}
