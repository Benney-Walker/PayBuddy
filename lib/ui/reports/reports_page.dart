import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/report.dart';
import '../../core/rules.dart';
import '../../core/txn_repository.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../settings/commission_sheet.dart';

/// Page 7: Reports. Totals for today, this week or this month, a daily
/// cash-in vs cash-out chart, and an estimated commission from the rates the
/// agent enters.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  ReportPeriod _period = ReportPeriod.week;
  List<TxnRecord> _rows = const [];
  int _loadedVersion = -1;
  bool _loaded = false;

  Future<void> _load() async {
    final app = context.read<AppState>();
    final r = _period.range(app.now());
    final rows = await app.repo.list(TxnQuery(from: r.from, to: r.to));
    if (mounted) {
      setState(() {
        _rows = rows;
        _loaded = true;
      });
    }
  }

  void _setPeriod(ReportPeriod p) {
    if (p == _period) return;
    setState(() => _period = p);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    if (_loadedVersion != app.historyVersion) {
      _loadedVersion = app.historyVersion;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
    final now = app.now();
    final report = Report.build(
      _rows,
      period: _period,
      now: now,
      cashInRate: app.commission(TxnType.cashIn),
      cashOutRate: app.commission(TxnType.cashOut),
    );

    String txns(int n) => n == 1 ? '1 transaction' : '$n transactions';
    final countSub = [
      '${report.done} done',
      '${report.failed} failed',
      if (report.needsCheck > 0) '${report.needsCheck} to check',
    ].join(' · ');

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Reports', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  ),
                  Text(_period.rangeLabel(now), style: TextStyle(fontSize: 13, color: c.muted)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<ReportPeriod>(
              segments: [for (final p in ReportPeriod.values) ButtonSegment(value: p, label: Text(p.label))],
              selected: {_period},
              showSelectedIcon: false,
              onSelectionChanged: (s) => _setPeriod(s.first),
              style: ButtonStyle(
                minimumSize: const WidgetStatePropertyAll(Size.fromHeight(44)),
                textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                foregroundColor: WidgetStatePropertyAll(c.text),
                backgroundColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected) ? c.tint : Colors.transparent,
                ),
                side: WidgetStatePropertyAll(BorderSide(color: c.outline)),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _Tile('Cash-in', formatCedis(report.cashIn), txns(report.cashInCount)),
                const SizedBox(width: 8),
                _Tile('Cash-out', formatCedis(report.cashOut), txns(report.cashOutCount)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _Tile('Transactions', '${report.total}', countSub),
                const SizedBox(width: 8),
                _Tile(
                  'Est. commission',
                  report.commission == null ? '—' : formatCedis(report.commission!),
                  report.commission == null ? 'Set your rates' : 'From your rates',
                ),
              ],
            ),
            if (_period != ReportPeriod.today) ...[
              const SizedBox(height: 12),
              _VolumeChart(days: report.days, period: _period, ready: _loaded),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.line),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Commission is an estimate',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Worked out from the rates you set. Your network statement is final.',
                          style: TextStyle(fontSize: 13, height: 1.4, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => const CommissionSheet(),
                    ),
                    child: const Text('Rates'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, this.sub);
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grouped bars: cash-in and cash-out per day.
class _VolumeChart extends StatelessWidget {
  const _VolumeChart({required this.days, required this.period, required this.ready});
  final List<DayVolume> days;
  final ReportPeriod period;
  final bool ready;

  static String _short(int pesewas) {
    final cedis = pesewas / 100;
    if (cedis >= 1000) return '${(cedis / 1000).toStringAsFixed(cedis >= 10000 ? 0 : 1)}k';
    return cedis.round().toString();
  }

  String _label(int i) {
    final d = days[i].day;
    if (period == ReportPeriod.week) return DateFormat('E').format(d);
    return (d.day - 1) % 7 == 0 ? '${d.day}' : '';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    var peak = -1, peakValue = 0;
    for (var i = 0; i < days.length; i++) {
      final v = math.max(days[i].cashIn, days[i].cashOut);
      if (v > peakValue) {
        peak = i;
        peakValue = v;
      }
    }
    final semantics = peak < 0
        ? 'No completed cash-in or cash-out in this period yet.'
        : 'Cash-in and cash-out per day. Highest day ${DateFormat('EEEE d MMMM').format(days[peak].day)} '
              'with ${formatCedis(peakValue)}.';

    Widget key(Color color, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(fontSize: 12, color: c.muted)),
      ],
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Daily volume (GH₵)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
              key(c.chartIn, 'Cash-in'),
              const SizedBox(width: 12),
              key(c.chartOut, 'Cash-out'),
            ],
          ),
          const SizedBox(height: 22),
          Semantics(
            label: semantics,
            excludeSemantics: true,
            child: SizedBox(
              height: 130,
              child: peak < 0 && ready
                  ? Center(
                      child: Text('No cash-in or cash-out yet', style: TextStyle(fontSize: 13, color: c.muted)),
                    )
                  : CustomPaint(
                      size: Size.infinite,
                      painter: _BarsPainter(
                        days: days,
                        peak: peak,
                        peakLabel: peak < 0 ? '' : _short(peakValue),
                        inColor: c.chartIn,
                        outColor: c.chartOut,
                        axis: c.outline,
                        grid: c.line,
                        text: c.text,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: Text(
                    _label(i),
                    textAlign: TextAlign.center,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.days,
    required this.peak,
    required this.peakLabel,
    required this.inColor,
    required this.outColor,
    required this.axis,
    required this.grid,
    required this.text,
  });

  final List<DayVolume> days;
  final int peak;
  final String peakLabel;
  final Color inColor;
  final Color outColor;
  final Color axis;
  final Color grid;
  final Color text;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final y in [0.0, h / 2]) {
      for (var x = 0.0; x < size.width; x += 6) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 3, size.width), y), gridPaint);
      }
    }
    canvas.drawLine(
      Offset(0, h),
      Offset(size.width, h),
      Paint()
        ..color = axis
        ..strokeWidth = 1,
    );
    if (days.isEmpty) return;

    final maxV = days.fold<int>(0, (m, d) => math.max(m, math.max(d.cashIn, d.cashOut)));
    if (maxV == 0) return;
    final top = maxV * 1.05;
    final slot = size.width / days.length;
    final barW = math.min(12.0, (slot - 4) / 2);
    const gap = 2.0;
    const r = Radius.circular(4);

    void bar(double x, int v, Color color) {
      if (v <= 0) return;
      final bh = math.max(2.0, v / top * (h - 6));
      canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(x, h - bh, barW, bh), topLeft: r, topRight: r),
        Paint()..color = color,
      );
    }

    for (var i = 0; i < days.length; i++) {
      final cx = slot * i + slot / 2;
      bar(cx - gap / 2 - barW, days[i].cashIn, inColor);
      bar(cx + gap / 2, days[i].cashOut, outColor);
    }

    if (peak >= 0 && peakLabel.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(
          text: peakLabel,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: text),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final v = math.max(days[peak].cashIn, days[peak].cashOut);
      final bh = math.max(2.0, v / top * (h - 6));
      final x = (slot * peak + slot / 2 - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(x, h - bh - tp.height - 2));
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.days != days || old.inColor != inColor || old.outColor != outColor || old.peakLabel != peakLabel;
}
