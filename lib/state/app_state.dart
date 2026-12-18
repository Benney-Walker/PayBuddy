import 'dart:async';

import 'package:flutter/material.dart';

import '../core/flow_repository.dart';
import '../core/models.dart';
import '../core/momo_sms.dart';
import '../core/result_parser.dart';
import '../core/settings_store.dart';
import '../core/txn_repository.dart';
import '../native/phone.dart';
import 'txn_run.dart';

/// Totals for the Home tiles.
class DayStats {
  const DayStats({
    this.cashIn = 0,
    this.cashInCount = 0,
    this.cashOut = 0,
    this.cashOutCount = 0,
    this.airtime = 0,
    this.airtimeCount = 0,
    this.total = 0,
    this.failed = 0,
  });

  final int cashIn;
  final int cashInCount;
  final int cashOut;
  final int cashOutCount;
  final int airtime;
  final int airtimeCount;

  /// Cash-ins, cash-outs and airtime (balance checks don't count).
  final int total;
  final int failed;

  factory DayStats.of(Iterable<TxnRecord> records) {
    var s = const DayStats();
    for (final r in records) {
      if (r.type == TxnType.balance) continue;
      final ok = r.status == TxnStatus.done;
      s = DayStats(
        cashIn: s.cashIn + (ok && r.type == TxnType.cashIn ? r.amount ?? 0 : 0),
        cashInCount: s.cashInCount + (ok && r.type == TxnType.cashIn ? 1 : 0),
        cashOut: s.cashOut + (ok && r.type == TxnType.cashOut ? r.amount ?? 0 : 0),
        cashOutCount: s.cashOutCount + (ok && r.type == TxnType.cashOut ? 1 : 0),
        airtime: s.airtime + (ok && r.type == TxnType.airtime ? r.amount ?? 0 : 0),
        airtimeCount: s.airtimeCount + (ok && r.type == TxnType.airtime ? 1 : 0),
        total: s.total + 1,
        failed: s.failed + (r.status == TxnStatus.failed ? 1 : 0),
      );
    }
    return s;
  }
}

/// App-wide state: setup status, SIM, float, today's numbers and the
/// transaction runner.
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState({
    required this.settings,
    required this.repo,
    required this.flows,
    required this.phone,
    DateTime Function()? clock,
  }) : now = clock ?? DateTime.now;

  final SettingsStore settings;
  final TxnRepository repo;
  final FlowRepository flows;
  final Phone phone;
  final DateTime Function() now;
  final parser = const ResultParser();

  bool accessibilityOn = false;
  bool callPermission = false;

  /// The agent allowed reading SMS (only MobileMoney's are used).
  bool smsPermission = false;
  List<SimCard> sims = const [];
  DayStats today = const DayStats();
  List<TxnRecord> recent = const [];

  /// Version name from pubspec.yaml, read from the installed app.
  String version = '';

  /// Bumped whenever history changes, so pages can reload.
  int historyVersion = 0;

  bool get welcomeSeen => settings.welcomeSeen;
  int? get simSlot => settings.simSlot;
  String get simLabel => settings.simLabel ?? 'No SIM chosen';
  bool get simChosen => settings.simSlot != null;
  int? get float => settings.float;
  DateTime? get floatUpdatedAt => settings.floatUpdatedAt;
  List<String> get mtnPrefixes => settings.mtnPrefixes;
  ThemeMode get themeMode => settings.themeMode;

  int get setupDone => [accessibilityOn, callPermission, simChosen].where((b) => b).length;
  bool get setupComplete => setupDone == 3;

  /// Home is shown only after setup is complete and the agent pressed
  /// Continue. If a permission is turned off later, setup shows again.
  bool get showHome => setupComplete && settings.setupConfirmed;

  void confirmSetup() {
    settings.setupConfirmed = true;
    notifyListeners();
  }

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    await checkPhone();
    await refresh();
    await syncSms();
    // The phone's SMS app saves the message a moment after it arrives.
    _smsSub = phone.momoSmsArrived.listen((_) => Future.delayed(const Duration(seconds: 3), syncSms));
  }

  StreamSubscription<void>? _smsSub;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _smsSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The agent may have just switched the service on in Settings, or
    // turned a permission off: check again whenever the app comes back.
    if (state == AppLifecycleState.resumed) checkPhone().then((_) => syncSms());
  }

  Future<void> checkPhone() async {
    if (version.isEmpty) {
      try {
        version = await phone.appVersion();
      } catch (_) {
        // Leave it blank; Settings then shows no number.
      }
    }
    accessibilityOn = await phone.isAccessibilityOn();
    callPermission = await phone.hasCallPermission();
    smsPermission = await phone.hasSmsPermission();
    sims = callPermission ? await phone.listSims() : const [];
    // The chosen SIM was taken out: ask again.
    if (settings.simSlot != null && callPermission && sims.isNotEmpty && !sims.any((s) => s.slot == settings.simSlot)) {
      settings.simSlot = null;
      settings.simLabel = null;
    }
    notifyListeners();
  }

  void markWelcomeSeen() {
    settings.welcomeSeen = true;
    notifyListeners();
  }

  Future<bool> requestSmsPermission() async {
    smsPermission = await phone.requestSmsPermission();
    notifyListeners();
    await syncSms();
    return smsPermission;
  }

  void dismissSmsPrompt() {
    settings.smsPromptDismissed = true;
    notifyListeners();
  }

  /// Show the "keep float in sync" card on Home.
  bool get showSmsPrompt => !smsPermission && !settings.smsPromptDismissed;

  Future<bool> requestCallPermission() async {
    final ok = await phone.requestCallPermission();
    await checkPhone();
    return ok;
  }

  void chooseSim(SimCard sim) {
    settings.simSlot = sim.slot;
    settings.simLabel = sim.label;
    notifyListeners();
  }

  void setThemeMode(ThemeMode m) {
    settings.themeMode = m;
    notifyListeners();
  }

  void setStepTimeout(int seconds) {
    settings.stepTimeoutSeconds = seconds;
    notifyListeners();
  }

  void setMtnPrefixes(List<String> p) {
    settings.mtnPrefixes = p;
    notifyListeners();
  }

  /// Reloads today's totals and the recent list.
  Future<void> refresh() async {
    final t = now();
    final start = DateTime(t.year, t.month, t.day);
    final rows = await repo.list(TxnQuery(from: start, to: start.add(const Duration(days: 1))));
    today = DayStats.of(rows);
    recent = (await repo.list(const TxnQuery(limit: 4)));
    historyVersion++;
    notifyListeners();
  }

  /// Starts a transaction. The caller shows the running overlay for it.
  TxnRun start(TxnType type, {String number = '', int? amount}) {
    _runs++;
    return TxnRun(app: this, type: type, script: flows.forType(type), number: number, amount: amount)..start();
  }

  /// Saves a finished run and updates the float.
  Future<TxnRecord> record(TxnRecord r) async {
    if (r.balanceAfter == null && r.status == TxnStatus.done) {
      final after = floatAfter(r);
      if (after != null) r = r.copyWith(balanceAfter: after);
    }
    final saved = await repo.insert(r);
    if (r.balanceAfter != null) settings.setFloat(r.balanceAfter!, r.createdAt);
    await refresh();
    return saved;
  }

  /// The float once [r] went through: cash-in, airtime and agent-to-agent
  /// are paid from the float, cash-out adds to it. Null when the float isn't known yet
  /// (no balance check so far) or [r] doesn't move it.
  int? floatAfter(TxnRecord r) {
    final f = float;
    final amount = r.amount;
    if (f == null || amount == null) return null;
    return switch (r.type) {
      TxnType.cashIn || TxnType.airtime || TxnType.toAgent => f - amount,
      TxnType.cashOut || TxnType.fromAgent => f + amount,
      TxnType.balance => null,
    };
  }

  /// The agent settled a "Needs check" transaction. Only one that went
  /// through moves the float, and only once.
  Future<TxnRecord> settle(TxnRecord r, {required bool wentThrough}) async {
    final wasOpen = r.status == TxnStatus.needsCheck;
    var updated = r.copyWith(
      status: wentThrough ? TxnStatus.done : TxnStatus.failed,
      note: wentThrough ? 'Marked as gone through by you.' : 'Marked as failed by you.',
    );
    final after = wasOpen && wentThrough && r.balanceAfter == null ? floatAfter(r) : null;
    if (after != null) updated = updated.copyWith(balanceAfter: after);
    await repo.update(updated);
    if (after != null) settings.setFloat(after, now());
    await refresh();
    return updated;
  }

  int _runs = 0;
  bool _syncing = false;
  final smsParser = const MomoSmsParser();

  /// A run ended (saved or not): SMS that came in meanwhile can be read now.
  void runEnded() {
    if (_runs > 0) _runs--;
    unawaited(syncSms());
  }

  /// Reads new MobileMoney SMS: the float follows the Current Balance they
  /// report, a waiting transaction they confirm is marked done, and ones
  /// made outside the app (or paid in by another agent) are added to
  /// History. Skipped while a transaction runs, so the run saves first.
  Future<void> syncSms() async {
    if (!smsPermission || _runs > 0 || _syncing) return;
    _syncing = true;
    try {
      final t = now();
      // First time: start from today, so old messages don't flood History.
      final since = settings.smsSince ?? DateTime(t.year, t.month, t.day);
      final list = await phone.readMomoSms(since);
      var changed = false;
      for (final m in list) {
        changed = await _applySms(m) || changed;
        settings.smsSince = m.at;
      }
      if (changed) await refresh();
    } catch (_) {
      // Reading SMS is a help, never a blocker: the agent can still tap
      // Check or It went through.
    } finally {
      _syncing = false;
    }
  }

  static const kSmsDoneNote = 'Confirmed by the MobileMoney SMS.';
  static const kSmsOutsideNote = 'Made outside PayBuddy. Read from the MobileMoney SMS.';
  static const kSmsReceivedNote = 'Paid in by another agent. Read from the MobileMoney SMS.';

  Future<bool> _applySms(SmsMessage m) async {
    final s = smsParser.parse(m.body);
    var changed = false;
    final at = floatUpdatedAt;
    final newer = at == null || !m.at.isBefore(at);
    if (s.balance != null && newer) {
      changed = float != s.balance;
      settings.setFloat(s.balance!, m.at);
    }
    final type = s.type, amount = s.amount;
    if (type == null || amount == null) return changed;
    if (s.txnId != null && await repo.byTxnId(s.txnId!) != null) return changed;

    final match = await _matchFor(type, amount, m.at);
    if (match != null) {
      final wasOpen = match.status == TxnStatus.needsCheck;
      if (wasOpen && s.balance == null) {
        final after = floatAfter(match);
        if (after != null) settings.setFloat(after, m.at);
      }
      await repo.update(
        match.copyWith(
          status: TxnStatus.done,
          note: wasOpen ? kSmsDoneNote : null,
          txnId: s.txnId,
          balanceAfter: match.balanceAfter ?? s.balance,
        ),
      );
      return true;
    }
    await repo.insert(
      TxnRecord(
        type: type,
        status: TxnStatus.done,
        createdAt: m.at,
        number: s.number,
        customerName: s.name,
        amount: amount,
        txnId: s.txnId,
        balanceAfter: s.balance,
        rawMessage: m.body,
        note: type == TxnType.fromAgent ? kSmsReceivedNote : kSmsOutsideNote,
      ),
    );
    return true;
  }

  /// The app's own record of the transaction an SMS reports: same type and
  /// amount, no transaction ID yet, made up to 2 hours before. A waiting one
  /// comes first, then the closest in time.
  Future<TxnRecord?> _matchFor(TxnType type, int amount, DateTime at) async {
    final rows = await repo.list(
      TxnQuery(
        from: at.subtract(const Duration(hours: 2)),
        to: at.add(const Duration(minutes: 10)),
        types: {type},
        statuses: const {TxnStatus.needsCheck, TxnStatus.done},
      ),
    );
    final c = rows.where((r) => r.amount == amount && r.txnId == null).toList()
      ..sort((a, b) {
        final open = (b.status == TxnStatus.needsCheck ? 1 : 0) - (a.status == TxnStatus.needsCheck ? 1 : 0);
        if (open != 0) return open;
        return a.createdAt.difference(at).abs().compareTo(b.createdAt.difference(at).abs());
      });
    return c.isEmpty ? null : c.first;
  }

  /// Numbers used before that start with what the agent typed.
  Future<List<KnownNumber>> knownNumbers(String digits) => repo.numbersStartingWith(digits);

  Future<void> deleteHistory() async {
    await repo.deleteAll();
    await refresh();
  }
}
