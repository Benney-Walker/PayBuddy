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

/// Page 7: Reports. Totals for today, this week or this month, and a daily
/// cash-in and cash-out line chart. No commission estimate: MTN does not publish
/// agent rates, so the app does not guess them.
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
    final report = Report.build(_rows, period: _period, now: now);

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
            Row(children: [_Tile('Transactions', '${report.total}', countSub)]),
            if (_period != ReportPeriod.today) ...[
              const SizedBox(height: 12),
              _VolumeChart(days: report.days, period: _period, ready: _loaded, today: now),
            ],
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
/// Ben, 29 Dec: two lines instead of bars (option A on the previews page).
/// Cash-in is a solid line, cash-out a dashed one, so they differ by more
/// than colour. Tapping or dragging across the chart picks a day, and the
/// strip above shows that day's amounts; it starts on the busiest day.
class _VolumeChart extends StatefulWidget {
  const _VolumeChart({required this.days, required this.period, required this.ready, required this.today});
  final List<DayVolume> days;
  final ReportPeriod period;
  final bool ready;
  final DateTime today;

  @override
  State<_VolumeChart> createState() => _VolumeChartState();
}

class _VolumeChartState extends State<_VolumeChart> {
  int? _picked;

  @override
  void didUpdateWidget(_VolumeChart old) {
    super.didUpdateWidget(old);
    if (old.period != widget.period) _picked = null;
  }

  List<DayVolume> get days => widget.days;

  /// Days after today have no figures yet, so the lines stop at today.
  int get _last {
    var last = -1;
    for (var i = 0; i < days.length; i++) {
      if (!days[i].day.isAfter(widget.today)) last = i;
    }
    return last;
  }

  String _label(int i) {
    final d = days[i].day;
    if (widget.period == ReportPeriod.week) return DateFormat('E').format(d);
    return (d.day - 1) % 7 == 0 ? '${d.day}' : '';
  }

  void _pickAt(double dx, double width) {
    final last = _last;
    if (last < 0 || days.length < 2) return;
    final plot = width - _LinesPainter.left - _LinesPainter.right;
    final i = ((dx - _LinesPainter.left) / plot * (days.length - 1)).round().clamp(0, last);
    if (i != _picked) setState(() => _picked = i);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final last = _last;
    var peak = -1, peakValue = 0;
    for (var i = 0; i <= last; i++) {
      final v = math.max(days[i].cashIn, days[i].cashOut);
      if (v > peakValue) {
        peak = i;
        peakValue = v;
      }
    }
    final empty = peak < 0;
    final picked = empty ? -1 : (_picked ?? peak);
    final semantics = empty
        ? 'No completed cash-in or cash-out in this period yet.'
        : 'Cash-in and cash-out per day. Highest day ${DateFormat('EEEE d MMMM').format(days[peak].day)} '
              'with ${formatCedis(peakValue)}.';

    Widget key(Color color, String text, {bool dashed = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(size: const Size(18, 10), painter: _KeyPainter(color, dashed)),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(fontSize: 12, color: c.muted)),
      ],
    );

    Widget dot(Color color) => Container(
      width: 10,
      height: 10,
      margin: const EdgeInsets.only(right: 5),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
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
              key(c.chartOut, 'Cash-out', dashed: true),
            ],
          ),
          if (!empty) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('chart-day'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border.all(color: c.line),
                borderRadius: BorderRadius.circular(10),
              ),
              child: DefaultTextStyle.merge(
                style: const TextStyle(fontSize: 12),
                child: Row(
                  children: [
                    Text(
                      DateFormat('E d MMM').format(days[picked].day),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          children: [
                            dot(c.chartIn),
                            Text('In ${formatCedis(days[picked].cashIn)}'),
                            const SizedBox(width: 10),
                            dot(c.chartOut),
                            Text('Out ${formatCedis(days[picked].cashOut)}'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Semantics(
            label: semantics,
            excludeSemantics: true,
            child: SizedBox(
              height: 150,
              child: empty && widget.ready
                  ? Center(
                      child: Text('No cash-in or cash-out yet', style: TextStyle(fontSize: 13, color: c.muted)),
                    )
                  : LayoutBuilder(
                      builder: (context, box) => GestureDetector(
                        key: const Key('chart-lines'),
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => _pickAt(d.localPosition.dx, box.maxWidth),
                        onHorizontalDragUpdate: (d) => _pickAt(d.localPosition.dx, box.maxWidth),
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _LinesPainter(
                            days: days,
                            last: last,
                            picked: picked,
                            inColor: c.chartIn,
                            outColor: c.chartOut,
                            grid: c.line,
                            guide: c.muted,
                            surface: c.surface,
                            text: c.muted,
                            strong: c.text,
                            labels: [for (var i = 0; i < days.length; i++) _label(i)],
                            font: DefaultTextStyle.of(context).style.fontFamily,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 4),
          if (!empty) Text('Tap a day to see its amounts.', style: TextStyle(fontSize: 12, color: c.muted)),
        ],
      ),
    );
  }
}

class _KeyPainter extends CustomPainter {
  _KeyPainter(this.color, this.dashed);
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(1, y), Offset(size.width - 1, y), p);
      return;
    }
    for (var x = 1.0; x < size.width - 1; x += 7) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 3.5, size.width - 1), y), p);
    }
  }

  @override
  bool shouldRepaint(_KeyPainter old) => old.color != color || old.dashed != dashed;
}

class _LinesPainter extends CustomPainter {
  _LinesPainter({
    required this.days,
    required this.last,
    required this.picked,
    required this.inColor,
    required this.outColor,
    required this.grid,
    required this.guide,
    required this.surface,
    required this.text,
    required this.strong,
    required this.labels,
    this.font,
  });

  /// Room for the axis labels on the left, and for the end dot on the right.
  static const left = 30.0;
  static const right = 12.0;

  final List<DayVolume> days;
  final int last;
  final int picked;
  final Color inColor;
  final Color outColor;
  final Color grid;
  final Color guide;
  final Color surface;
  final Color text;
  final Color strong;

  /// Day names under the chart, one per day ('' leaves a day unlabelled).
  final List<String> labels;

  /// The app's font: a painter doesn't pick it up on its own.
  final String? font;

  static String _short(double cedis) {
    if (cedis >= 1000) return '${(cedis / 1000).toStringAsFixed(cedis % 1000 == 0 ? 0 : 1)}k';
    return cedis.round().toString();
  }

  /// A round step for the gridlines, so the top label reads like 2k or 500.
  static double _niceTop(double cedis) {
    if (cedis <= 0) return 100;
    final mag = math.pow(10, (math.log(cedis) / math.ln10).floor()).toDouble();
    for (final m in [1, 2, 2.5, 5, 10]) {
      if (m * mag >= cedis) return m * mag;
    }
    return 10 * mag;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const top = 8.0;
    final bottom = size.height - 22;
    final width = size.width - left - right;
    final maxV = days.fold<int>(0, (m, d) => math.max(m, math.max(d.cashIn, d.cashOut)));
    final topCedis = _niceTop(maxV / 100);

    double x(int i) => left + (days.length < 2 ? width / 2 : width * i / (days.length - 1));
    double y(int pesewas) => bottom - (bottom - top) * (pesewas / 100) / topCedis;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in [0.0, 0.5, 1.0]) {
      final gy = bottom - (bottom - top) * f;
      canvas.drawLine(Offset(left, gy), Offset(size.width - right, gy), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: _short(topCedis * f),
          style: TextStyle(fontSize: 10, color: text, fontFamily: font),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(left - 6 - tp.width, gy - tp.height / 2));
    }
    for (var i = 0; i < labels.length; i++) {
      if (labels[i].isEmpty) continue;
      final on = i == picked;
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            fontSize: 11,
            color: on ? strong : text,
            fontWeight: on ? FontWeight.w700 : FontWeight.w400,
            fontFamily: font,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final lx = (x(i) - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(lx, size.height - tp.height));
    }
    if (last < 0 || maxV == 0) return;

    if (picked >= 0) {
      final px = x(picked);
      for (var gy = top; gy < bottom; gy += 5) {
        canvas.drawLine(Offset(px, gy), Offset(px, math.min(gy + 2, bottom)), Paint()..color = guide);
      }
    }

    Path line(int Function(DayVolume) value) {
      final path = Path()..moveTo(x(0), y(value(days[0])));
      for (var i = 1; i <= last; i++) {
        final x0 = x(i - 1), x1 = x(i);
        final y0 = y(value(days[i - 1])), y1 = y(value(days[i]));
        final mid = (x1 - x0) / 2;
        // Control points level with each end, so the curve never overshoots.
        path.cubicTo(x0 + mid, y0, x1 - mid, y1, x1, y1);
      }
      return path;
    }

    Paint stroke(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Cash-out first and dashed, so cash-in stays on top where they cross.
    final outPath = line((d) => d.cashOut);
    final outPaint = stroke(outColor);
    for (final m in outPath.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, math.min(d + 6, m.length)), outPaint);
      }
    }
    canvas.drawPath(line((d) => d.cashIn), stroke(inColor));

    // A month has too many days for a dot on each: only the picked one.
    final dots = days.length <= 10;
    for (final (color, value) in [(outColor, (DayVolume d) => d.cashOut), (inColor, (DayVolume d) => d.cashIn)]) {
      for (var i = 0; i <= last; i++) {
        if (!dots && i != picked) continue;
        final r = i == picked ? 5.0 : 3.5;
        final o = Offset(x(i), y(value(days[i])));
        canvas.drawCircle(o, r + 2, Paint()..color = surface);
        canvas.drawCircle(o, r, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) =>
      old.days != days ||
      old.picked != picked ||
      old.last != last ||
      old.labels.join() != labels.join() ||
      old.inColor != inColor ||
      old.outColor != outColor;
}
