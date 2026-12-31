import 'package:intl/intl.dart';
import 'models.dart';

/// Default MTN Ghana prefixes. Editable in Settings.
const List<String> kDefaultMtnPrefixes = ['024', '025', '053', '054', '055', '059'];

final _money = NumberFormat('#,##0.00', 'en_US');
final _moneyShort = NumberFormat('#,##0', 'en_US');

/// "GH₵ 4,250.00"
String formatCedis(int pesewas) => 'GH₵ ${_money.format(pesewas / 100)}';

/// "₵4,250.00"
String formatCedisCompact(int pesewas) => '₵${_money.format(pesewas / 100)}';

/// "₵3,200" (whole cedis, for tiles).
String formatCedisShort(int pesewas) => '₵${_moneyShort.format((pesewas / 100).round())}';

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

/// Longest reference the form takes for an agent payment.
const kMaxReference = 30;

/// The agent's reference with spaces tidied, or null when nothing is left.
String? cleanReference(String? typed) {
  final s = (typed ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
  return s.isEmpty ? null : s;
}

/// What to type at MTN's "Enter Reference": the agent's own, else 00 (what
/// agents type when they don't track one).
String referenceForUssd(String? typed) => cleanReference(typed) ?? '00';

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

/// Agent-set limits (Ben, 29 Dec): an amount AT or above the limit gets an
/// alert before the run, to catch typing mistakes. Null = no limit.
bool reachesLimit(int amount, int? limit) => limit != null && limit > 0 && amount >= limit;

/// Ben, 29 Dec: warn, never block. The agent sees an alert and may go on
/// after checking the amount (true would refuse the amount instead).
const kLimitBlocks = false;

/// MTN's Flexi data bundles take any amount from GH₵ 0.03 to GH₵ 399.
const kBundleMin = 3;
const kBundleMax = 39900;

/// Midnight bundle (Ben, 29 Dec): exactly GH₵ 3 is MTN's fixed bundle; less
/// is Flexi (GHC 0 - 2.99); more isn't sold.
const kMidnightFixed = 300;
const kMidnightMax = 300;

/// The amounts a bundle of [t] can be bought for, in pesewas.
({int min, int max}) bundleRange(TxnType t) =>
    t.isMidnight ? (min: 1, max: kMidnightMax) : (min: kBundleMin, max: kBundleMax);

/// Home warns that airtime is getting finished from GH₵ 20 down (Ben, 31 Dec).
const kAirtimeLow = 2000;
