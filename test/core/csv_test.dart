import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/csv_export.dart';
import 'package:pay_buddy/core/models.dart';

void main() {
  test('csv quotes cells, masks numbers on request and defuses formulas', () {
    final r = TxnRecord(
      type: TxnType.cashIn,
      status: TxnStatus.done,
      createdAt: DateTime(2026, 12, 14, 10, 42),
      number: '0241234567',
      customerName: '=HACK()',
      amount: 20000,
      rawMessage: 'Line "one"\nline two',
    );
    final full = toCsv([r]).split('\n');
    expect(full[0], startsWith('"date","time","type"'));
    expect(full[1], contains('"2026-12-14","10:42","Cash-in","0241234567","\'=HACK()","200.00","Done"'));
    expect(full[1], contains('"Line ""one"" line two"'));
    expect(toCsv([r], fullNumbers: false), contains('"024 *** 4567"'));
  });
}
