import 'package:intl/intl.dart';

import 'models.dart';
import 'rules.dart';

const kCsvColumns = [
  'date',
  'time',
  'type',
  'number',
  'name',
  'amount',
  'status',
  'transaction ID',
  'reference',
  'balance after',
  'SIM',
  'network message',
];

/// History as CSV (oldest first), for Excel or Google Sheets.
String toCsv(List<TxnRecord> records, {bool fullNumbers = true}) {
  final b = StringBuffer()..writeln(kCsvColumns.map(_cell).join(','));
  final sorted = [...records]..sort((a, z) => a.createdAt.compareTo(z.createdAt));
  for (final r in sorted) {
    b.writeln(
      [
        DateFormat('yyyy-MM-dd').format(r.createdAt),
        DateFormat('HH:mm').format(r.createdAt),
        r.type.label,
        r.number.isEmpty ? '' : (fullNumbers ? r.number : maskNumber(r.number)),
        r.customerName ?? '',
        r.amount == null ? '' : (r.amount! / 100).toStringAsFixed(2),
        r.status.label,
        r.txnId ?? '',
        r.reference ?? '',
        r.balanceAfter == null ? '' : (r.balanceAfter! / 100).toStringAsFixed(2),
        r.simLabel,
        r.rawMessage,
      ].map(_cell).join(','),
    );
  }
  return b.toString();
}

String _cell(String v) {
  // Quote everything that could break a cell, and stop spreadsheet apps
  // reading a value as a formula.
  var s = v.replaceAll('\r', ' ').replaceAll('\n', ' ');
  if (RegExp(r'^[=+\-@]').hasMatch(s)) s = "'$s";
  return '"${s.replaceAll('"', '""')}"';
}
