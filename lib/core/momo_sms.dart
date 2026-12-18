import 'models.dart';

/// One SMS from "MobileMoney", read on the phone. Nothing leaves the phone.
class SmsMessage {
  const SmsMessage({required this.body, required this.at, this.sender = 'MobileMoney'});
  final String body;
  final DateTime at;
  final String sender;
}

/// What a MobileMoney SMS says, as far as PayBuddy needs it.
class MomoSms {
  const MomoSms({this.type, this.amount, this.balance, this.txnId, this.name, this.number = ''});

  /// The kind of transaction, or null when the message is about something
  /// else (it may still carry a balance).
  final TxnType? type;

  /// In pesewas.
  final int? amount;

  /// The float after it, in pesewas: "Current Balance" (Ben's rule), else
  /// "new balance".
  final int? balance;
  final String? txnId;

  /// Customer, or the agent or business that paid.
  final String? name;

  /// 10 local digits, when the message names a number.
  final String number;
}

/// Reads MobileMoney SMS. MTN's wording varies (colons, spaces, case), so
/// every pattern is loose. Samples from Ben's phone, 2026-12-18:
///
/// - "Cash In made for GHS 10.00 to PAUL APPIAH. Current Balance: GHS 5288.03 …"
/// - "Cash Out made for GHS 500.00 for MICHAEL YEBOAH.Current Balance GHS 5298.03 …"
/// - "Your payment of GHS 9.00 to MTN AIRTIME has been completed … Your new
///   balance: GHS 5279.03 … Reference: MTNAIRTIME for 233XXXXXXXXX. Financial
///   Transaction Id: 96374525340 …"
/// - "Payment received for GHS 10000.00 from HARRY MENSAH … ENTERPRISE Current
///   Balance: GHS 10875.53 . … Transaction ID: 96314040710 …"
class MomoSmsParser {
  const MomoSmsParser();

  static const _num = r'(\d[\d,]*(?:\.\d{1,2})?)';
  static const _cedi = r'(?:GHS|GH₵|GHC|₵)\s*';

  static final _current = RegExp('current\\s+balance\\s*:?\\s*$_cedi$_num', caseSensitive: false);
  static final _newBalance = RegExp('new\\s+balance\\s*:?\\s*$_cedi$_num', caseSensitive: false);
  static final _txnId = RegExp(r'transaction\s+id\s*:?\s*(\d{6,})', caseSensitive: false);

  static final _cashIn = RegExp('cash\\s*in\\s+made\\s+for\\s+$_cedi$_num\\s+to\\s+(.+?)\\s*\\.', caseSensitive: false);
  static final _cashOut = RegExp(
    'cash\\s*out\\s+made\\s+for\\s+$_cedi$_num\\s+for\\s+(.+?)\\s*\\.',
    caseSensitive: false,
  );
  static final _airtime = RegExp(
    'payment\\s+of\\s+$_cedi$_num\\s+to\\s+MTN\\s+AIRTIME[\\s\\S]*?for\\s+(233\\d{9}|0\\d{9})',
    caseSensitive: false,
  );
  static final _received = RegExp(
    'payment\\s+received\\s+for\\s+$_cedi$_num\\s+from\\s+(.+?)\\s+current\\s+balance',
    caseSensitive: false,
  );
  static final _paidAgent = RegExp(
    'payment\\s+made\\s+for\\s+$_cedi$_num\\s+to\\s+(233\\d{9}|0\\d{9})',
    caseSensitive: false,
  );

  MomoSms parse(String body) {
    final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    final balance = _amount(_current.firstMatch(text)?.group(1)) ?? _amount(_newBalance.firstMatch(text)?.group(1));
    final txnId = _txnId.firstMatch(text)?.group(1);

    MomoSms of(TxnType type, RegExpMatch m, {String? name, String number = ''}) =>
        MomoSms(type: type, amount: _amount(m.group(1)), balance: balance, txnId: txnId, name: name, number: number);

    if (_cashIn.firstMatch(text) case final m?) return of(TxnType.cashIn, m, name: m.group(2)!.trim());
    if (_cashOut.firstMatch(text) case final m?) return of(TxnType.cashOut, m, name: m.group(2)!.trim());
    if (_airtime.firstMatch(text) case final m?) return of(TxnType.airtime, m, number: _local(m.group(2)!));
    if (_received.firstMatch(text) case final m?) return of(TxnType.fromAgent, m, name: m.group(2)!.trim());
    if (_paidAgent.firstMatch(text) case final m?) return of(TxnType.toAgent, m, number: _local(m.group(2)!));
    return MomoSms(balance: balance, txnId: txnId);
  }

  static String _local(String n) => n.startsWith('233') ? '0${n.substring(3)}' : n;

  static int? _amount(String? s) {
    if (s == null) return null;
    final v = double.tryParse(s.replaceAll(',', ''));
    return v == null ? null : (v * 100).round();
  }
}
