import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/report.dart';
import 'package:pay_buddy/core/rules.dart';

void main() {
  // Monday 14 December 2026.
  final now = DateTime(2026, 12, 14, 10, 50);

  TxnRecord rec(TxnType type, TxnStatus s, int amount, DateTime at) =>
      TxnRecord(type: type, status: s, amount: amount, createdAt: at, number: '0241234567');

  test('period ranges and labels', () {
    final sat = DateTime(2026, 12, 19, 9);
    expect(ReportPeriod.week.range(sat).from, DateTime(2026, 12, 14));
    expect(ReportPeriod.week.range(sat).to, DateTime(2026, 12, 21));
    expect(ReportPeriod.week.rangeLabel(sat), '14 – 20 Dec');
    expect(ReportPeriod.week.rangeLabel(DateTime(2026, 12, 31)), '28 Dec – 3 Jan');
    expect(ReportPeriod.today.range(now).to, DateTime(2026, 12, 15));
    expect(ReportPeriod.today.rangeLabel(now), '14 Dec');
    expect(ReportPeriod.month.range(now).from, DateTime(2026, 12, 1));
    expect(ReportPeriod.month.range(now).to, DateTime(2027, 1, 1));
    expect(ReportPeriod.month.rangeLabel(now), 'December 2026');
  });

  test('totals count only completed cash-in and cash-out, per day', () {
    final rows = [
      rec(TxnType.cashIn, TxnStatus.done, 20000, DateTime(2026, 12, 14, 8)),
      rec(TxnType.cashIn, TxnStatus.done, 100000, DateTime(2026, 12, 15, 8)), // outside today
      rec(TxnType.cashOut, TxnStatus.done, 50000, DateTime(2026, 12, 14, 9)),
      rec(TxnType.cashIn, TxnStatus.failed, 15000, DateTime(2026, 12, 14, 9)),
      rec(TxnType.cashOut, TxnStatus.needsCheck, 30000, DateTime(2026, 12, 14, 9)),
      rec(TxnType.balance, TxnStatus.done, 0, DateTime(2026, 12, 14, 9)),
    ];
    final r = Report.build(rows, period: ReportPeriod.today, now: now);
    expect(r.cashIn, 20000);
    expect(r.cashInCount, 1);
    expect(r.cashOut, 50000);
    expect(r.total, 4);
    expect((r.done, r.failed, r.needsCheck), (2, 1, 1));
    expect(r.commission, isNull);
    expect(r.days.length, 1);

    final w = Report.build(rows, period: ReportPeriod.week, now: now);
    expect(w.days.length, 7);
    expect(w.days[1].cashIn, 100000);
    expect(w.days[0].cashOut, 50000);
    expect(Report.build(rows, period: ReportPeriod.month, now: now).days.length, 31);
  });

  test('commission uses percent and cap per transaction', () {
    final rows = [
      rec(TxnType.cashIn, TxnStatus.done, 20000, DateTime(2026, 12, 14, 8)), // 0.5% = 100
      rec(TxnType.cashIn, TxnStatus.done, 200000, DateTime(2026, 12, 14, 8)), // 1000 capped at 500
      rec(TxnType.cashOut, TxnStatus.done, 40000, DateTime(2026, 12, 14, 8)), // no cash-out rate
    ];
    final r = Report.build(
      rows,
      period: ReportPeriod.today,
      now: now,
      cashInRate: const CommissionRate(percent: 0.5, maxPerTxn: 500),
    );
    expect(r.commission, 600);
  });
}
