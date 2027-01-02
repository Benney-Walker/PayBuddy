import 'dart:async';

import 'package:flutter/material.dart';

import '../core/flow_repository.dart';
import '../core/models.dart';
import '../core/ready_made.dart';
import '../core/result_parser.dart';
import '../core/rules.dart';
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
      if (r.type.isCheck) continue;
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
/// How long after a data bundle request the app first asks whether MTN's
/// Mobile Money prompt went through, and how long "Not yet" waits.
const kBundleAskDelay = Duration(seconds: 45);
const kBundleAskAgain = Duration(minutes: 2);

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState({
    required this.settings,
    required this.repo,
    required this.flows,
    required this.phone,
    this.readyMade = kReadyMade,
    DateTime Function()? clock,
  }) : now = clock ?? DateTime.now {
    // Agents who set up an older version already know the app: no guide.
    if (settings.guideStep == null && settings.setupConfirmed) settings.guideStep = 0;
    // Left halfway on another page: start that part again from Home.
    final step = settings.guideStep ?? 0;
    if (step >= 6 && step <= 8) settings.guideStep = 5;
    if (step >= 11 && step <= 12) settings.guideStep = 10;
  }

  final SettingsStore settings;
  final TxnRepository repo;
  final FlowRepository flows;
  final Phone phone;

  /// Everything More offers.
  final List<ReadyMade> readyMade;
  final DateTime Function() now;
  final parser = const ResultParser();

  bool accessibilityOn = false;
  bool callPermission = false;
  List<SimCard> sims = const [];
  DayStats today = const DayStats();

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

  /// The SIM's airtime as last read, or null before the first check.
  int? get airtimeLeft => settings.airtimeLeft;
  DateTime? get airtimeLeftAt => settings.airtimeLeftAt;
  bool get airtimeIsLow => airtimeLeft != null && airtimeLeft! <= kAirtimeLow;
  List<String> get mtnPrefixes => settings.mtnPrefixes;
  ThemeMode get themeMode => settings.themeMode;

  int get setupDone => [accessibilityOn, callPermission, simChosen].where((b) => b).length;
  bool get setupComplete => setupDone == 3;

  /// Home is shown once setup was completed and the agent pressed Continue.
  /// A permission turned off later brings a pop-up over Home (Ben, 29 Dec),
  /// not the checklist; only a lost SIM choice goes back to setup.
  bool get showHome => settings.setupConfirmed && simChosen;

  /// A permission transactions need is off.
  bool get missingPermission => !accessibilityOn || !callPermission;

  /// The agent tapped Later on the permission pop-up; it shows again the
  /// next time the app comes to the front.
  bool permissionPromptSnoozed = false;

  void snoozePermissionPrompt() {
    permissionPromptSnoozed = true;
    notifyListeners();
  }

  /// Both limits must be set before Home (Ben, 29 Dec), also for agents
  /// who set up an older version.
  bool get limitsMissing => settings.airtimeLimit == null || settings.moneyLimit == null;

  /// Show the limits step: once, until the agent sets both or skips it.
  bool get needsLimits => limitsMissing && !settings.limitsSkipped;

  void skipLimits() {
    settings.limitsSkipped = true;
    notifyListeners();
  }

  void confirmSetup() {
    settings.setupConfirmed = true;
    // A new agent gets the guide once Home opens (Ben, 2 Jan).
    settings.guideStep ??= 1;
    notifyListeners();
  }

  // ---- First-install guide (Ben, 2 Jan) ----

  /// The step the guide is on: 1 to [kGuideSteps], then the "You're ready"
  /// card; 0 when it isn't running.
  int get guideStep => settings.guideStep ?? 0;

  /// The guide shows over Home, after setup and never over a question that
  /// comes first: a permission that is off, the top up question, a bundle.
  bool get guideOn =>
      guideStep > 0 && showHome && !needsLimits && !missingPermission && !askTopUp && bundleToAsk == null;

  /// The cash-in part of the guide is practice: the form never dials.
  bool get guidePractice => guideOn && guideStep >= 6 && guideStep <= 8;

  void guideGo(int step) {
    settings.guideStep = step;
    notifyListeners();
  }

  /// Finished or skipped. Settings can start it again.
  void finishGuide() {
    settings.guideStep = 0;
    settings.guideDoneAt = now();
    notifyListeners();
  }

  void startGuide() => guideGo(1);

  // ---- Morning reminder (Ben, 2 Jan) ----

  bool _today(DateTime? at) {
    final t = now();
    return at != null && !at.isBefore(DateTime(t.year, t.month, t.day));
  }

  bool get moneyCheckedToday => _today(settings.moneyCheckedAt);
  bool get airtimeCheckedToday => _today(settings.airtimeCheckedAt);

  /// The pop-up asking to check both balances: the first time the app opens
  /// each day, until both were checked with Check, or Later until tomorrow.
  /// It waits for the questions that come first, and the guide covers it on
  /// the day the guide runs.
  bool get showMorning {
    if (!showHome || needsLimits || missingPermission || askTopUp || bundleToAsk != null) return false;
    if (guideStep > 0 || _today(settings.guideDoneAt)) return false;
    if (moneyCheckedToday && airtimeCheckedToday) return false;
    final until = settings.morningSnoozedUntil;
    return until == null || now().isAfter(until);
  }

  void snoozeMorning() {
    final t = now();
    settings.morningSnoozedUntil = DateTime(t.year, t.month, t.day + 1);
    notifyListeners();
  }

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    await checkPhone();
    await refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The agent may have just switched the service on in Settings, or
    // turned a permission off: check again whenever the app comes back.
    if (state == AppLifecycleState.resumed) {
      permissionPromptSnoozed = false;
      bundleAskSnoozedUntil = null;
      checkPhone();
    }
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

  Future<bool> requestCallPermission() async {
    final ok = await phone.requestCallPermission();
    await checkPhone();
    return ok;
  }

  void chooseSim(SimCard sim) {
    // The airtime and the number belong to the other SIM.
    if (settings.simSlot != sim.slot) {
      settings.clearAirtimeLeft();
      settings.ownNumber = null;
      settings.topUpAskSnoozedUntil = null;
    }
    settings.simSlot = sim.slot;
    settings.simLabel = sim.label;
    notifyListeners();
  }

  void setThemeMode(ThemeMode m) {
    settings.themeMode = m;
    notifyListeners();
  }

  /// The ready-made transactions the agent added, in the order added.
  List<ReadyMade> get shortcuts => [
    for (final id in settings.shortcuts) ...readyMade.where((r) => r.id == id && r.ready),
  ];

  bool isShortcut(ReadyMade r) => settings.shortcuts.contains(r.id);

  void setShortcut(ReadyMade r, bool on) {
    settings.shortcuts = [...settings.shortcuts.where((id) => id != r.id), if (on) r.id];
    notifyListeners();
  }

  void setStepTimeout(int seconds) {
    settings.stepTimeoutSeconds = seconds;
    notifyListeners();
  }

  /// The agent's limit for [t]. Cash-in, cash-out and to agent share the
  /// money limit. Everything under Airtime & data shares the airtime limit
  /// (Ben, 29 Dec), so a type added later gets it by default. Null = no limit.
  int? limitFor(TxnType t) => t.isCheck ? null : (t.isMoney ? settings.moneyLimit : settings.airtimeLimit);

  void setAirtimeLimit(int? pesewas) {
    settings.airtimeLimit = pesewas;
    notifyListeners();
  }

  void setMoneyLimit(int? pesewas) {
    settings.moneyLimit = pesewas;
    notifyListeners();
  }

  /// Top up airtime (Ben, 1 Jan) buys a regular amount for the agent's own
  /// number. Both are asked for once and can be changed in Settings.
  String? get ownNumber => settings.ownNumber;
  int? get topUpAmount => settings.topUpAmount;
  bool get topUpReady => ownNumber != null && topUpAmount != null;

  /// What the phone knows as the agent SIM's number, to fill in the form.
  /// Many SIMs don't carry it.
  String? get simNumber {
    for (final s in sims) {
      if (s.slot == simSlot && s.number != null && checkNumber(s.number!, mtnPrefixes) != NumberCheck.invalid) {
        return normalizeNumber(s.number!);
      }
    }
    return null;
  }

  /// Saves the agent's number and top up amount. The first save asks
  /// nothing; any later change asks for the phone's fingerprint, face or
  /// screen lock first (Ben, 1 Jan: someone who picks up the phone must not
  /// be able to point Top up at their own number). Whatever isn't passed
  /// keeps the saved values.
  Future<TopUpSave> setTopUp(String number, int amount) async {
    final clean = normalizeNumber(number);
    final first = ownNumber == null && topUpAmount == null;
    final same = clean == ownNumber && amount == topUpAmount;
    if (!first && !same) {
      if (!await phone.isDeviceSecure()) return TopUpSave.noScreenLock;
      if (!await phone.authenticate('Change airtime top up')) return TopUpSave.notPassed;
    }
    settings.ownNumber = clean;
    settings.topUpAmount = amount;
    notifyListeners();
    return TopUpSave.saved;
  }

  /// Ask for the number and amount over Home: until they are saved, a day
  /// after each "Later", and never on top of another question.
  bool get askTopUp {
    if (topUpReady || !showHome || needsLimits || missingPermission || bundleToAsk != null) return false;
    final until = settings.topUpAskSnoozedUntil;
    return until == null || now().isAfter(until);
  }

  void snoozeTopUpAsk() {
    settings.topUpAskSnoozedUntil = now().add(const Duration(days: 1));
    notifyListeners();
  }

  void setMtnPrefixes(List<String> p) {
    settings.mtnPrefixes = p;
    notifyListeners();
  }

  /// Reloads today's totals.
  Future<void> refresh() async {
    final t = now();
    final start = DateTime(t.year, t.month, t.day);
    final rows = await repo.list(TxnQuery(from: start, to: start.add(const Duration(days: 1))));
    today = DayStats.of(rows);
    openBundles = await repo.list(
      TxnQuery(types: {...TxnType.values.where((t) => t.isBundle)}, statuses: const {TxnStatus.needsCheck}, limit: 10),
    );
    historyVersion++;
    notifyListeners();
  }

  /// Data bundles still waiting for the agent to say whether they
  /// went through (Ben, 29 Dec: keep asking until they answer).
  List<TxnRecord> openBundles = const [];

  /// "Not yet" on the question: ask again after this, or when the app comes
  /// back to the front.
  DateTime? bundleAskSnoozedUntil;

  /// The data bundle to ask about now, if any. Not in the first moments, while
  /// the agent is still answering MTN's prompt.
  TxnRecord? get bundleToAsk {
    final t = now();
    final until = bundleAskSnoozedUntil;
    if (until != null && t.isBefore(until)) return null;
    for (final r in openBundles) {
      if (!t.isBefore(r.createdAt.add(kBundleAskDelay))) return r;
    }
    return null;
  }

  void snoozeBundleAsk() {
    bundleAskSnoozedUntil = now().add(kBundleAskAgain);
    notifyListeners();
  }

  /// Starts a transaction. The caller shows the running overlay for it.
  TxnRun start(TxnType type, {String number = '', int? amount, String? reference}) {
    return TxnRun(
      app: this,
      type: type,
      script: flows.forRun(type, amount: amount),
      number: number,
      amount: amount,
      reference: reference,
    )..start();
  }

  /// Saves a finished run and updates the float. A balance or commission check
  /// is not a transaction: it updates the float (balance only) but is not saved
  /// (Ben, 30 Dec), so the returned record has no id.
  Future<TxnRecord> record(TxnRecord r) async {
    if (r.type == TxnType.airtimeLeft && r.status == TxnStatus.done && r.amount != null) {
      settings.setAirtimeLeft(r.amount!, r.createdAt);
      settings.airtimeCheckedAt = r.createdAt;
    }
    if (r.type == TxnType.balance && r.status == TxnStatus.done && r.balanceAfter != null) {
      settings.moneyCheckedAt = r.createdAt;
    }
    // MTN confirmed it at once; one saved as Needs check comes off in settle.
    if (r.status == TxnStatus.done) _moveAirtime(r);
    if (r.balanceAfter == null && r.status == TxnStatus.done) {
      final after = floatAfter(r);
      _forgetWrongFloat(r);
      if (after != null) r = r.copyWith(balanceAfter: after);
    }
    final saved = r.type.isCheck ? r : await repo.insert(r);
    if (r.balanceAfter != null) settings.setFloat(r.balanceAfter!, r.createdAt);
    await refresh();
    return saved;
  }

  /// The float once [r] went through: cash-in, airtime and agent-to-agent
  /// are paid from the float, cash-out adds to it. Null when the float isn't known yet
  /// (no balance check so far), was too low to be right, or [r] doesn't move it.
  int? floatAfter(TxnRecord r) {
    final after = _moved(r);
    return after == null || after < 0 ? null : after;
  }

  /// [r] went through. If it cost more than the float, the float was out of
  /// date and what is left is unknown: Home asks for a balance check again.
  void _forgetWrongFloat(TxnRecord r) {
    if (r.balanceAfter == null && (_moved(r) ?? 0) < 0) settings.clearFloat();
  }

  int? _moved(TxnRecord r) {
    final f = float;
    final amount = r.amount;
    if (f == null || amount == null) return null;
    return switch (r.type) {
      TxnType.cashIn || TxnType.airtime || TxnType.toAgent => f - amount,
      TxnType.cashOut => f + amount,
      // A data bundle is paid by Mobile Money: once the agent says it went
      // through, it comes off the float (Ben, 29 Dec).
      TxnType.dataBundle || TxnType.midnightBundle => f - amount,
      // Paid with the SIM's airtime, not from the float (Ben, 30 Dec).
      TxnType.dataBundleAirtime || TxnType.midnightBundleAirtime => null,
      TxnType.balance || TxnType.commission || TxnType.airtimeLeft => null,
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
    if (wasOpen && wentThrough) _forgetWrongFloat(r);
    await repo.update(updated);
    if (after != null) settings.setFloat(after, now());
    if (wasOpen && wentThrough) _moveAirtime(r);
    await refresh();
    return updated;
  }

  /// A bundle paid by airtime went through: take it off the airtime left. A
  /// top up of the agent's own number adds to it. Neither counts when the
  /// airtime was checked afterwards and already shows it.
  void _moveAirtime(TxnRecord r) {
    final left = airtimeLeft, at = settings.airtimeLeftAt;
    final topUp = r.type == TxnType.airtime && ownNumber != null && normalizeNumber(r.number) == ownNumber;
    if (!(r.type.paidByAirtime || topUp) || r.amount == null || left == null || at == null) return;
    if (at.isAfter(r.createdAt)) return;
    // Keep the check's own time, so a second bundle is taken off too.
    final after = topUp ? left + r.amount! : left - r.amount!;
    settings.setAirtimeLeft(after > 0 ? after : 0, at);
  }

  /// Numbers used before that start with what the agent typed.
  Future<List<KnownNumber>> knownNumbers(String digits) => repo.numbersStartingWith(digits);

  /// Deleting and exporting history ask for the phone's lock.
  bool get historyLock => settings.historyLock;

  /// The Home reminder to protect history: after setup, until it's on,
  /// back a day after each "Later".
  bool get showLockReminder {
    if (historyLock || !showHome || showMorning || guideOn) return false;
    final until = settings.lockReminderSnoozedUntil;
    return until == null || now().isAfter(until);
  }

  /// The Home card asking to set limits (Ben chose option A, 30 Dec): while
  /// a limit is missing, back a day after each "Later".
  bool get showLimitsReminder {
    if (!limitsMissing || !showHome || showMorning || guideOn) return false;
    final until = settings.limitsReminderSnoozedUntil;
    return until == null || now().isAfter(until);
  }

  void snoozeLimitsReminder() {
    settings.limitsReminderSnoozedUntil = now().add(const Duration(days: 1));
    notifyListeners();
  }

  void snoozeLockReminder() {
    settings.lockReminderSnoozedUntil = now().add(const Duration(days: 1));
    notifyListeners();
  }

  /// Turns the history lock on or off. Either way the agent must pass the
  /// phone's lock first. Returns false when the phone has no screen lock
  /// (to turn on) or the agent didn't pass.
  Future<bool> setHistoryLock(bool on) async {
    if (on && !await phone.isDeviceSecure()) return false;
    if (!await phone.authenticate(on ? 'Protect history' : 'Stop protecting history')) return false;
    settings.historyLock = on;
    notifyListeners();
    return true;
  }

  /// Lets a protected action go ahead: true when the lock is off, or the
  /// agent passed the phone's lock.
  Future<bool> unlockHistory(String title) async => !historyLock || await phone.authenticate(title);

  Future<void> deleteHistory() async {
    await repo.deleteAll();
    await refresh();
  }
}

/// How saving the airtime top up went.
enum TopUpSave { saved, notPassed, noScreenLock }
