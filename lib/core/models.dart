/// Kinds of transaction the app can run.
enum TxnType {
  cashIn('cash_in', 'Cash-in'),
  cashOut('cash_out', 'Cash-out'),
  airtime('airtime', 'Airtime'),
  toAgent('to_agent', 'To agent'),

  /// Another agent paid this agent. Seen only in MobileMoney SMS: the app
  /// never runs it, so it has no flow script.
  fromAgent('from_agent', 'From agent'),
  balance('balance', 'Balance check');

  const TxnType(this.id, this.label);

  /// Also the id of the flow script that runs it.
  final String id;
  final String label;

  /// Types the app runs over USSD (each has a flow script).
  static List<TxnType> get runnable => values.where((t) => t != fromAgent).toList();

  static TxnType fromId(String id) => values.firstWhere((t) => t.id == id, orElse: () => TxnType.cashIn);
}

/// Final state of a transaction record.
enum TxnStatus {
  done('done', 'Done'),
  failed('failed', 'Failed'),

  /// The app could not read the final message. The agent must check their
  /// SMS and mark it as gone through or failed.
  needsCheck('check', 'Needs check');

  const TxnStatus(this.id, this.label);
  final String id;
  final String label;

  static TxnStatus fromId(String id) => values.firstWhere((t) => t.id == id, orElse: () => TxnStatus.needsCheck);
}

/// One row of the local history.
class TxnRecord {
  const TxnRecord({
    this.id,
    required this.type,
    required this.status,
    required this.createdAt,
    this.number = '',
    this.customerName,
    this.amount,
    this.txnId,
    this.balanceAfter,
    this.simLabel = '',
    this.rawMessage = '',
    this.note,
  });

  final int? id;
  final TxnType type;
  final TxnStatus status;
  final DateTime createdAt;

  /// Customer number as 10 local digits, e.g. 0241234567. Empty for a
  /// balance check.
  final String number;
  final String? customerName;

  /// Amount in pesewas (GH₵ 1 = 100 pesewas). For a balance check: the
  /// balance that was read.
  final int? amount;
  final String? txnId;

  /// Float after the transaction, in pesewas: read from the network's
  /// message (balance check), or worked out from the float before it.
  final int? balanceAfter;
  final String simLabel;

  /// The network's final message, exactly as received.
  final String rawMessage;

  /// Why it failed or stopped, in the app's words.
  final String? note;

  TxnRecord copyWith({TxnStatus? status, String? note, int? id, int? balanceAfter, String? txnId}) => TxnRecord(
    id: id ?? this.id,
    type: type,
    status: status ?? this.status,
    createdAt: createdAt,
    number: number,
    customerName: customerName,
    amount: amount,
    txnId: txnId ?? this.txnId,
    balanceAfter: balanceAfter ?? this.balanceAfter,
    simLabel: simLabel,
    rawMessage: rawMessage,
    note: note ?? this.note,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'type': type.id,
    'status': status.id,
    'created_at': createdAt.millisecondsSinceEpoch,
    'number': number,
    'customer_name': customerName,
    'amount': amount,
    'txn_id': txnId,
    'balance_after': balanceAfter,
    'sim_label': simLabel,
    'raw_message': rawMessage,
    'note': note,
  };

  factory TxnRecord.fromMap(Map<String, Object?> m) => TxnRecord(
    id: m['id'] as int?,
    type: TxnType.fromId(m['type'] as String),
    status: TxnStatus.fromId(m['status'] as String),
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
    number: (m['number'] as String?) ?? '',
    customerName: m['customer_name'] as String?,
    amount: m['amount'] as int?,
    txnId: m['txn_id'] as String?,
    balanceAfter: m['balance_after'] as int?,
    simLabel: (m['sim_label'] as String?) ?? '',
    rawMessage: (m['raw_message'] as String?) ?? '',
    note: m['note'] as String?,
  );
}

/// A SIM card the phone can dial from.
class SimCard {
  const SimCard({required this.slot, required this.carrier, this.number, this.subscriptionId});

  /// 0-based slot index. "SIM 1" is slot 0.
  final int slot;
  final String carrier;
  final String? number;
  final int? subscriptionId;

  String get label => 'SIM ${slot + 1} · $carrier';

  bool get looksLikeMtn => carrier.toUpperCase().contains('MTN');

  factory SimCard.fromMap(Map<Object?, Object?> m) => SimCard(
    slot: (m['slot'] as int?) ?? 0,
    carrier: (m['carrier'] as String?)?.trim().isNotEmpty == true ? (m['carrier'] as String).trim() : 'Unknown',
    number: (m['number'] as String?)?.trim().isNotEmpty == true ? m['number'] as String : null,
    subscriptionId: m['subscriptionId'] as int?,
  );
}

/// A customer number used before, for the form's suggestions.
class KnownNumber {
  const KnownNumber(this.number, {this.name});

  /// 10 local digits, e.g. 0241234567.
  final String number;

  /// Last customer name the network showed for it, if any.
  final String? name;
}
