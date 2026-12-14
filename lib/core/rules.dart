import 'package:intl/intl.dart';

/// Default MTN Ghana prefixes. Editable in Settings.
const List<String> kDefaultMtnPrefixes = ['024', '025', '053', '054', '055', '059'];

final _money = NumberFormat('#,##0.00', 'en_US');
final _moneyShort = NumberFormat('#,##0', 'en_US');

/// "GH₵ 4,250.00"
String formatCedis(int pesewas) => 'GH₵ ${_money.format(pesewas / 100)}';

/// "₵4,250.00"
String formatCedisCompact(int pesewas) => '₵${_money.format(pesewas / 100)}';

/// "₵3,200" (whole cedis, for tiles).
String formatCedisShort(int pesewas) =>
    '₵${_moneyShort.format((pesewas / 100).round())}';

/// Keeps digits only and turns +233 / 233 numbers into the local 0XXXXXXXXX
/// form. Returns what it can; validity is checked by [checkNumber].
String normalizeNumber(String input) {
  var d = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('233') && d.length == 12) d = '0${d.substring(3)}';
  if (d.length == 9 && !d.startsWith('0')) d = '0$d';
  return d;
}

/// "024 123 4567"
String formatNumber(String number) {
  final d = normalizeNumber(number);
  if (d.length != 10) return number;
  return '${d.substring(0, 3)} ${d.substring(3, 6)} ${d.substring(6)}';
}

/// "024 *** 4567"
String maskNumber(String number) {
  final d = normalizeNumber(number);
  if (d.length != 10) return number;
  return '${d.substring(0, 3)} *** ${d.substring(6)}';
}

enum NumberCheck {
  /// Too short, too long or not a Ghana mobile number.
  invalid,

  /// Starts with one of the MTN prefixes.
  mtn,

  /// Valid number, but not an MTN prefix: warn only, never block, since
  /// customers can port their number to MTN.
  otherPrefix,
}

NumberCheck checkNumber(String input, List<String> mtnPrefixes) {
  final d = normalizeNumber(input);
  if (d.length != 10 || !d.startsWith('0')) return NumberCheck.invalid;
  final prefix = d.substring(0, 3);
  return mtnPrefixes.contains(prefix) ? NumberCheck.mtn : NumberCheck.otherPrefix;
}

/// Parses "1,200.50" or "200" into pesewas. Returns null when it isn't an
/// amount of at least 1 pesewa with at most 2 decimals.
int? parseAmount(String input) {
  final s = input.replaceAll(',', '').replaceAll(' ', '').trim();
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(s)) return null;
  final parts = s.split('.');
  final cedis = int.parse(parts[0]);
  final pes = parts.length > 1 ? int.parse(parts[1].padRight(2, '0')) : 0;
  final total = cedis * 100 + pes;
  return total > 0 ? total : null;
}

/// The amount as typed into the USSD box: "200" or "200.50".
String amountForUssd(int pesewas) {
  final cedis = pesewas ~/ 100;
  final pes = pesewas % 100;
  return pes == 0 ? '$cedis' : '$cedis.${pes.toString().padLeft(2, '0')}';
}

/// Parses an amount the network wrote, e.g. "GHS 4,050.00" -> 405000.
int? parseNetworkAmount(String s) {
  final m = RegExp(r'(\d[\d,]*)(?:\.(\d{1,2}))?').firstMatch(s);
  if (m == null) return null;
  final cedis = int.tryParse(m.group(1)!.replaceAll(',', ''));
  if (cedis == null) return null;
  final pes = m.group(2) == null ? 0 : int.parse(m.group(2)!.padRight(2, '0'));
  return cedis * 100 + pes;
}

/// Rule from the mockups: a cash-in above the current float is blocked
/// (the agent's e-float pays for it). Cash-out adds to the float, so it is
/// never blocked here. An unknown float blocks nothing.
bool cashInExceedsFloat(int amount, int? float) => float != null && amount > float;

/// Commission estimate for one transaction.
class CommissionRate {
  const CommissionRate({required this.percent, this.maxPerTxn});
  final double percent;

  /// Cap in pesewas, or null for no cap.
  final int? maxPerTxn;

  int commissionFor(int amount) {
    final c = (amount * percent / 100).round();
    return maxPerTxn != null && c > maxPerTxn! ? maxPerTxn! : c;
  }
}
