import 'flow_script.dart';
import 'models.dart';
import 'rules.dart';

/// What the app could read from the network's final message.
class ParsedResult {
  const ParsedResult({required this.status, this.txnId, this.amount, this.balance, this.reason});

  final TxnStatus status;
  final String? txnId;

  /// Amount the message mentions, in pesewas.
  final int? amount;

  /// New balance the message mentions, in pesewas.
  final int? balance;

  /// For a failure: the network's reason in short, e.g. "wrong PIN".
  final String? reason;
}

/// Reads the final USSD (or SMS) message. It is deliberately cautious: when
/// it can't tell success from failure it answers [TxnStatus.needsCheck], so
/// the agent checks before serving the customer twice.
class ResultParser {
  const ResultParser();

  static final _successWords = RegExp(
    r'\b(successful(ly)?|success|completed|approved|you have (sent|received|cashed)|has been (sent|received|credited|debited))\b',
    caseSensitive: false,
  );

  static final _failureReasons = <RegExp, String>{
    RegExp(r'(wrong|invalid|incorrect)\s+(pin|mm pin|password)', caseSensitive: false): 'wrong PIN',
    RegExp(r'insufficient\s+(funds|balance)|not enough', caseSensitive: false): 'not enough balance',
    RegExp(r'(invalid|wrong|unknown)\s+(number|msisdn|account|subscriber|recipient)', caseSensitive: false):
        'invalid customer number',
    RegExp(r'(limit|maximum).{0,20}(exceeded|reached)|exceeds?.{0,20}limit', caseSensitive: false): 'limit reached',
    RegExp(r'(not registered|unregistered|no (mobile money|momo) account)', caseSensitive: false):
        'customer is not registered for Mobile Money',
    RegExp(r'(connection problem|invalid mmi|ussd code (is )?invalid|network (error|busy))', caseSensitive: false):
        'connection problem',
    RegExp(r'(timed? ?out|session (has )?expired|session ended)', caseSensitive: false): 'the session timed out',
    RegExp(r'\b(cancel+ed|declined|rejected)\b', caseSensitive: false): 'it was cancelled',
    RegExp(
      r'\b(failed|failure|unsuccessful|not successful|could not be (completed|processed)|error)\b',
      caseSensitive: false,
    ): 'the transaction failed',
  };

  static final _txnId = RegExp(
    r'(?:financial\s+)?(?:transaction|trans\.?|txn|ref(?:erence)?)\s*(?:id|no\.?|number|#)?\s*[:#.\-]?\s*([A-Za-z0-9]{6,})',
    caseSensitive: false,
  );

  static final _balance = RegExp(
    r'(?:new|current|available|your)?\s*(?:e-?float\s+)?balance\s*(?:is|:|of)?\s*(?:GHS|GH₵|GHC|₵|cedis?)?\s*(\d[\d,]*(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  /// MTN: "Current Balance: GHS 4,776.03, Available Balance: GHS 4,776.03".
  /// The float shown on Home is the current balance (Ben, 2026-12-18).
  static final _current = RegExp(
    r'current\s+balance\s*(?:is|:|of)?\s*(?:(?:GHS|GH₵|GHC|₵|cedis?)\s*)*(\d[\d,]*(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  /// MTN: "Current Commission Balance: GHS GHS 83.08, Available Commission
  /// Balance: GHS 83.08" (yes, GHS twice). The current one is shown, as for
  /// the float.
  static final _commission = RegExp(
    r'current\s+commission\s+balance\s*(?:is|:|of)?\s*(?:(?:GHS|GH₵|GHC|₵|cedis?)\s*)*(\d[\d,]*(?:\.\d{1,2})?)',
    caseSensitive: false,
  );
  static final _availableCommission = RegExp(
    r'available\s+commission\s+balance\s*(?:is|:|of)?\s*(?:(?:GHS|GH₵|GHC|₵|cedis?)\s*)*(\d[\d,]*(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  /// The available commission in a commission check reply, when MTN sends it.
  int? availableCommission(String message) => _matchAmount(_availableCommission, message);

  /// MTN's reply to *124#: "Your a/c is GHC3.48,SMS: 3229Units,J4u:0.00GHC,BOR
  /// a/c 0.00GHC" (Ben's photo, 31 Dec). Only the first amount is the main
  /// airtime.
  static final _airtimeLeft = RegExp(
    r'your\s+a/c\s+is\s*:?\s*(?:(?:GHS|GH₵|GHC|₵)\s*)?(\d[\d,]*(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final _amount = RegExp(r'(?:GHS|GH₵|GHC|₵)\s*(\d[\d,]*(?:\.\d{1,2})?)', caseSensitive: false);

  /// [success] holds the flow's own words for "it went through", e.g. MTN's
  /// "Receive Cash In made from".
  ParsedResult parse(String message, {required TxnType type, List<String> success = const []}) {
    final text = message.trim();
    if (text.isEmpty) return const ParsedResult(status: TxnStatus.needsCheck);

    // Before anything else: this reply holds nothing but the SIM's airtime,
    // which must never change the float.
    if (type == TxnType.airtimeLeft) {
      final left = _matchAmount(_airtimeLeft, text);
      return left != null
          ? ParsedResult(status: TxnStatus.done, amount: left)
          : const ParsedResult(status: TxnStatus.needsCheck);
    }

    // A commission reply also says "Balance": that is not the float.
    final balance = type == TxnType.commission ? null : _matchAmount(_current, text) ?? _matchAmount(_balance, text);
    final txnId = _findTxnId(text);
    final amounts = _amount.allMatches(text).map((m) => parseNetworkAmount(m.group(1)!)).whereType<int>().toList();
    final amount = amounts.isEmpty ? null : amounts.first;

    // A failure word wins over a success word ("not successful").
    for (final e in _failureReasons.entries) {
      if (e.key.hasMatch(text)) {
        return ParsedResult(status: TxnStatus.failed, reason: e.value, balance: balance);
      }
    }

    // Commission first, and with no balance: it must never change the float.
    if (type == TxnType.commission) {
      final commission = _matchAmount(_commission, text) ?? _matchAmount(_availableCommission, text);
      return commission != null
          ? ParsedResult(status: TxnStatus.done, amount: commission)
          : const ParsedResult(status: TxnStatus.needsCheck);
    }

    if (type == TxnType.balance) {
      return balance != null
          ? ParsedResult(status: TxnStatus.done, balance: balance, amount: balance)
          : const ParsedResult(status: TxnStatus.needsCheck);
    }

    final n = normalizeScreen(text);
    if (_successWords.hasMatch(text) || success.any((w) => n.contains(normalizeScreen(w)))) {
      return ParsedResult(status: TxnStatus.done, txnId: txnId, amount: amount, balance: balance);
    }
    // A transaction ID together with a new balance is as good as a success
    // word: networks only send both after money moved.
    if (txnId != null && balance != null) {
      return ParsedResult(status: TxnStatus.done, txnId: txnId, amount: amount, balance: balance);
    }
    return ParsedResult(status: TxnStatus.needsCheck, txnId: txnId, amount: amount, balance: balance);
  }

  String? _findTxnId(String text) {
    for (final m in _txnId.allMatches(text)) {
      final id = m.group(1)!;
      // An ID has digits; skip words like "Transaction successful".
      if (RegExp(r'\d').hasMatch(id)) return id;
    }
    return null;
  }

  int? _matchAmount(RegExp re, String text) {
    final m = re.firstMatch(text);
    return m == null ? null : parseNetworkAmount(m.group(1)!);
  }
}
