import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../core/txn_repository.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../widgets.dart';
import 'history_detail_page.dart';

enum DateChoice {
  today('Today'),
  yesterday('Yesterday'),
  last7('Last 7 days'),
  thisMonth('This month'),
  custom('Pick dates');

  const DateChoice(this.label);
  final String label;
}

/// The History filters.
class HistoryFilter {
  const HistoryFilter({this.date = DateChoice.today, this.range, this.types = const {}, this.statuses = const {}});

  final DateChoice date;

  /// For [DateChoice.custom].
  final DateTimeRange? range;
  final Set<TxnType> types;
  final Set<TxnStatus> statuses;

  HistoryFilter copyWith({DateChoice? date, DateTimeRange? range, Set<TxnType>? types, Set<TxnStatus>? statuses}) =>
      HistoryFilter(
        date: date ?? this.date,
        range: range ?? this.range,
        types: types ?? this.types,
        statuses: statuses ?? this.statuses,
      );

  String get dateLabel => date == DateChoice.custom && range != null
      ? '${DateFormat('d MMM').format(range!.start)} – ${DateFormat('d MMM').format(range!.end)}'
      : date.label;

  String get typeLabel => types.isEmpty ? 'All types' : types.map((t) => t.label).join(', ');
  String get statusLabel => statuses.isEmpty ? 'Any status' : statuses.map((s) => s.label).join(', ');

  TxnQuery query(DateTime now, String search) {
    final today = DateTime(now.year, now.month, now.day);
    final (from, to) = switch (date) {
      DateChoice.today => (today, today.add(const Duration(days: 1))),
      DateChoice.yesterday => (today.subtract(const Duration(days: 1)), today),
      DateChoice.last7 => (today.subtract(const Duration(days: 6)), today.add(const Duration(days: 1))),
      DateChoice.thisMonth => (DateTime(now.year, now.month), today.add(const Duration(days: 1))),
      DateChoice.custom =>
        range == null
            ? (today, today.add(const Duration(days: 1)))
            : (range!.start, DateTime(range!.end.year, range!.end.month, range!.end.day).add(const Duration(days: 1))),
    };
    return TxnQuery(from: from, to: to, types: types, statuses: statuses, search: search);
  }
}

/// Page 6: History with search, filters and day groups.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final _search = TextEditingController();
  HistoryFilter _filter = const HistoryFilter();
  List<TxnRecord> _rows = const [];
  int _loadedVersion = -1;

  @override
  void initState() {
    super.initState();
    _search.addListener(_load);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    final rows = await app.repo.list(_filter.query(app.now(), _search.text));
    if (mounted) setState(() => _rows = rows);
  }

  Future<void> _openFilter() async {
    final f = await showModalBottomSheet<HistoryFilter>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(initial: _filter, search: _search.text),
    );
    if (f != null) {
      setState(() => _filter = f);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    if (_loadedVersion != app.historyVersion) {
      _loadedVersion = app.historyVersion;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }

    // Group by day, newest first.
    final groups = <DateTime, List<TxnRecord>>{};
    for (final r in _rows) {
      groups.putIfAbsent(DateTime(r.createdAt.year, r.createdAt.month, r.createdAt.day), () => []).add(r);
    }
    final now = app.now();
    final today = DateTime(now.year, now.month, now.day);
    String dayTitle(DateTime d) => d == today
        ? 'Today'
        : d == today.subtract(const Duration(days: 1))
        ? 'Yesterday'
        : DateFormat('EEE d MMM').format(d);

    Widget chip(String label, bool active) => Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: OutlinedButton(
        onPressed: _openFilter,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          backgroundColor: active ? c.tint : Colors.transparent,
          side: BorderSide(color: active ? c.selBorder : c.outline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [Text(label), const SizedBox(width: 2), const Icon(Icons.arrow_drop_down, size: 18)],
        ),
      ),
    );

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            sliver: SliverList.list(
              children: [
                const SizedBox(
                  height: 44,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('History', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    hintText: 'Number, name or transaction ID',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(tooltip: 'Clear search', onPressed: _search.clear, icon: const Icon(Icons.close)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(26),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  children: [
                    chip(_filter.dateLabel, true),
                    chip(_filter.typeLabel, _filter.types.isNotEmpty),
                    chip(_filter.statusLabel, _filter.statuses.isNotEmpty),
                  ],
                ),
              ],
            ),
          ),
          if (_rows.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  _search.text.isEmpty
                      ? 'No transactions for ${_filter.dateLabel.toLowerCase()}.'
                      : 'Nothing matches your search.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: c.muted),
                ),
              ),
            ),
          for (final e in groups.entries)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              sliver: SliverList.list(
                children: [
                  _DayHeader(title: dayTitle(e.key), rows: e.value),
                  for (final r in e.value) ...[
                    TxnRow(
                      r,
                      onTap: () =>
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => HistoryDetailPage(record: r))),
                    ),
                    const Divider(),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.title, required this.rows});
  final String title;
  final List<TxnRecord> rows;

  @override
  Widget build(BuildContext context) {
    var cashIn = 0, cashOut = 0, n = 0;
    for (final r in rows) {
      if (r.type == TxnType.balance) continue;
      n++;
      if (r.status != TxnStatus.done) continue;
      if (r.type == TxnType.cashIn) cashIn += r.amount ?? 0;
      if (r.type == TxnType.cashOut) cashOut += r.amount ?? 0;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'In ${formatCedisShort(cashIn)} · Out ${formatCedisShort(cashOut)} · $n txns',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 12, color: context.c.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, required this.search});
  final HistoryFilter initial;
  final String search;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late HistoryFilter _f = widget.initial;
  int? _count;

  @override
  void initState() {
    super.initState();
    _countNow();
  }

  Future<void> _countNow() async {
    final app = context.read<AppState>();
    final n = (await app.repo.list(_f.query(app.now(), widget.search))).length;
    if (mounted) setState(() => _count = n);
  }

  void _set(HistoryFilter f) {
    setState(() => _f = f);
    _countNow();
  }

  Future<void> _pickDates() async {
    final app = context.read<AppState>();
    final now = app.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: now,
      initialDateRange: _f.range,
    );
    if (r != null) _set(_f.copyWith(date: DateChoice.custom, range: r));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget opt(String label, bool on, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: Semantics(
        selected: on,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            backgroundColor: on ? c.tint : Colors.transparent,
            side: BorderSide(color: on ? c.selBorder : c.outline),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          child: Text(label),
        ),
      ),
    );
    Widget group(String title, List<Widget> opts) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.muted),
        ),
        const SizedBox(height: 8),
        Wrap(children: opts),
        const SizedBox(height: 6),
      ],
    );

    Set<T> toggle<T>(Set<T> s, T v) => s.contains(v) ? ({...s}..remove(v)) : {...s, v};

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Filter', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            group('Date', [
              for (final d in DateChoice.values)
                opt(
                  d == DateChoice.custom && _f.date == d ? _f.dateLabel : d.label,
                  _f.date == d,
                  () => d == DateChoice.custom ? _pickDates() : _set(_f.copyWith(date: d)),
                ),
            ]),
            group('Type', [
              for (final t in TxnType.values)
                opt(t.label, _f.types.contains(t), () => _set(_f.copyWith(types: toggle(_f.types, t)))),
            ]),
            group('Status', [
              for (final s in TxnStatus.values)
                opt(s.label, _f.statuses.contains(s), () => _set(_f.copyWith(statuses: toggle(_f.statuses, s)))),
            ]),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => _set(const HistoryFilter()), child: const Text('Clear')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, _f),
                    child: Text(_count == null ? 'Show results' : 'Show $_count result${_count == 1 ? '' : 's'}'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
