import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/csv_export.dart';
import '../../core/models.dart';
import '../../core/txn_repository.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

enum _Period {
  today('Today'),
  week('This week'),
  month('This month'),
  custom('Pick dates');

  const _Period(this.label);
  final String label;
}

/// Page 8c: export history to CSV.
class ExportSheet extends StatefulWidget {
  const ExportSheet({super.key});

  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  _Period _period = _Period.week;
  DateTimeRange? _range;
  bool _fullNumbers = true;
  List<TxnRecord>? _rows;

  @override
  void initState() {
    super.initState();
    _load();
  }

  (DateTime, DateTime) _bounds() {
    final now = context.read<AppState>().now();
    final today = DateTime(now.year, now.month, now.day);
    final end = today.add(const Duration(days: 1));
    return switch (_period) {
      _Period.today => (today, end),
      _Period.week => (today.subtract(Duration(days: today.weekday - 1)), end),
      _Period.month => (DateTime(now.year, now.month), end),
      _Period.custom =>
        _range == null
            ? (today, end)
            : (_range!.start, DateTime(_range!.end.year, _range!.end.month, _range!.end.day + 1)),
    };
  }

  Future<void> _load() async {
    final (from, to) = _bounds();
    final rows = await context.read<AppState>().repo.list(TxnQuery(from: from, to: to));
    if (mounted) setState(() => _rows = rows);
  }

  Future<void> _choose(_Period p) async {
    if (p == _Period.custom) {
      final now = context.read<AppState>().now();
      final r = await showDateRangePicker(context: context, firstDate: DateTime(2024), lastDate: now);
      if (r == null) return;
      _range = r;
    }
    setState(() => _period = p);
    _load();
  }

  String get _fileName {
    final (from, to) = _bounds();
    final f = DateFormat('yyyy-MM-dd');
    return 'paybuddy_${f.format(from)}_to_${f.format(to.subtract(const Duration(days: 1)))}.csv';
  }

  Future<void> _save() async {
    final app = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await app.phone.saveTextFile(_fileName, toCsv(_rows!, fullNumbers: _fullNumbers), 'text/csv');
    if (ok) {
      messenger.showSnackBar(const SnackBar(content: Text('CSV saved')));
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _share() async {
    final app = context.read<AppState>();
    await app.phone.shareTextFile(_fileName, toCsv(_rows!, fullNumbers: _fullNumbers), 'text/csv');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (from, to) = _bounds();
    final last = to.subtract(const Duration(days: 1));
    final span = from == last
        ? DateFormat('d MMM').format(from)
        : '${DateFormat('d').format(from)} – ${DateFormat('d MMM').format(last)}';
    final n = _rows?.length;
    final has = n != null && n > 0;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Export to CSV', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            Text(
              'Period',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.muted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _Period.values)
                  OutlinedButton(
                    onPressed: () => _choose(p),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      backgroundColor: p == _period ? c.tint : Colors.transparent,
                      side: BorderSide(color: p == _period ? c.selBorder : c.outline),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    child: Text(p.label),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n == null ? 'Counting…' : '$n transaction${n == 1 ? '' : 's'} · $span',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Columns: ${kCsvColumns.join(', ')}',
                    style: TextStyle(fontSize: 14, height: 1.5, color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              value: _fullNumbers,
              onChanged: (v) => setState(() => _fullNumbers = v ?? true),
              title: const Text('Show full customer numbers', style: TextStyle(fontSize: 15)),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              activeColor: c.selBorder,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: has ? _save : null, child: const Text('Save to phone')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(onPressed: has ? _share : null, child: const Text('Share')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
