import 'package:intl/intl.dart';

import 'models.dart';
import 'rules.dart';

/// The periods on the Reports page.
enum ReportPeriod {
  today('Today'),
  week('This week'),
  month('This month');

  const ReportPeriod(this.label);
  final String label;

  /// Inclusive start and exclusive end of the period that contains [now].
  /// Weeks start on Monday.
  ({DateTime from, DateTime to}) range(DateTime now) {
    final day = DateTime(now.year, now.month, now.day);
    return switch (this) {
      ReportPeriod.today => (from: day, to: DateTime(day.year, day.month, day.day + 1)),
      ReportPeriod.week => (
        from: DateTime(day.year, day.month, day.day - (day.weekday - 1)),
        to: DateTime(day.year, day.month, day.day - (day.weekday - 1) + 7),
      ),
      ReportPeriod.month => (from: DateTime(day.year, day.month), to: DateTime(day.year, day.month + 1)),
    };
  }

  /// Short label for the range, e.g. "14 Dec", "8 – 14 Dec" or "December 2026".
  String rangeLabel(DateTime now) {
    final r = range(now);
    final last = DateTime(r.to.year, r.to.month, r.to.day - 1);
    return switch (this) {
      ReportPeriod.today => DateFormat('d MMM').format(r.from),
      ReportPeriod.week =>
        r.from.month == last.month
            ? '${r.from.day} – ${DateFormat('d MMM').format(last)}'
            : '${DateFormat('d MMM').format(r.from)} – ${DateFormat('d MMM').format(last)}',
      ReportPeriod.month => DateFormat('MMMM y').format(r.from),
    };
  }
}

/// Completed cash-in and cash-out volume for one day, in pesewas.
class DayVolume {
  const DayVolume(this.day, {this.cashIn = 0, this.cashOut = 0});
  final DateTime day;
  final int cashIn;
  final int cashOut;
}

/// Totals for one period. Amounts are pesewas and count only completed
/// transactions; balance checks are left out.
class Report {
  const Report({
    required this.cashIn,
    required this.cashInCount,
    required this.cashOut,
    required this.cashOutCount,
    required this.total,
    required this.done,
    required this.failed,
    required this.needsCheck,
    required this.commission,
    required this.days,
  });

  final int cashIn;
  final int cashInCount;
  final int cashOut;
  final int cashOutCount;

  /// Cash-ins and cash-outs in any state.
  final int total;
  final int done;
  final int failed;
  final int needsCheck;

  /// Estimated commission, or null when the agent has set no rates.
  final int? commission;

  /// One entry per day of the period, oldest first.
  final List<DayVolume> days;

  factory Report.build(
    Iterable<TxnRecord> records, {
    required ReportPeriod period,
    required DateTime now,
    CommissionRate? cashInRate,
    CommissionRate? cashOutRate,
  }) {
    final r = period.range(now);
    final days = <DateTime, (int, int)>{};
    for (var d = r.from; d.isBefore(r.to); d = DateTime(d.year, d.month, d.day + 1)) {
      days[d] = (0, 0);
    }
    var cashIn = 0, cashInCount = 0, cashOut = 0, cashOutCount = 0;
    var total = 0, done = 0, failed = 0, check = 0, commission = 0;
    for (final t in records) {
      if (t.type == TxnType.balance) continue;
      if (t.createdAt.isBefore(r.from) || !t.createdAt.isBefore(r.to)) continue;
      total++;
      switch (t.status) {
        case TxnStatus.failed:
          failed++;
          continue;
        case TxnStatus.needsCheck:
          check++;
          continue;
        case TxnStatus.done:
          done++;
      }
      final amount = t.amount ?? 0;
      final key = DateTime(t.createdAt.year, t.createdAt.month, t.createdAt.day);
      final (i, o) = days[key] ?? (0, 0);
      if (t.type == TxnType.cashIn) {
        cashIn += amount;
        cashInCount++;
        days[key] = (i + amount, o);
        commission += cashInRate?.commissionFor(amount) ?? 0;
      } else {
        cashOut += amount;
        cashOutCount++;
        days[key] = (i, o + amount);
        commission += cashOutRate?.commissionFor(amount) ?? 0;
      }
    }
    return Report(
      cashIn: cashIn,
      cashInCount: cashInCount,
      cashOut: cashOut,
      cashOutCount: cashOutCount,
      total: total,
      done: done,
      failed: failed,
      needsCheck: check,
      commission: cashInRate == null && cashOutRate == null ? null : commission,
      days: [for (final e in days.entries) DayVolume(e.key, cashIn: e.value.$1, cashOut: e.value.$2)],
    );
  }
}
