import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rules.dart';

/// Small settings, kept in shared preferences.
class SettingsStore {
  SettingsStore(this._p);

  final SharedPreferences _p;

  static Future<SettingsStore> open() async => SettingsStore(await SharedPreferences.getInstance());

  bool get welcomeSeen => _p.getBool('welcome_seen') ?? false;
  set welcomeSeen(bool v) => _p.setBool('welcome_seen', v);

  /// The agent pressed Continue on the setup checklist once.
  bool get setupConfirmed => _p.getBool('setup_confirmed') ?? false;
  set setupConfirmed(bool v) => _p.setBool('setup_confirmed', v);

  /// Slot of the agent SIM (0 = SIM 1), or null before onboarding.
  int? get simSlot => _p.getInt('sim_slot');
  set simSlot(int? v) => v == null ? _p.remove('sim_slot') : _p.setInt('sim_slot', v);

  String? get simLabel => _p.getString('sim_label');
  set simLabel(String? v) => v == null ? _p.remove('sim_label') : _p.setString('sim_label', v);

  int get stepTimeoutSeconds => _p.getInt('step_timeout') ?? 30;
  set stepTimeoutSeconds(int v) => _p.setInt('step_timeout', v);

  List<String> get mtnPrefixes => _p.getStringList('mtn_prefixes') ?? kDefaultMtnPrefixes;
  set mtnPrefixes(List<String> v) => _p.setStringList('mtn_prefixes', v);

  ThemeMode get themeMode =>
      ThemeMode.values.firstWhere((m) => m.name == _p.getString('theme'), orElse: () => ThemeMode.system);
  set themeMode(ThemeMode m) => _p.setString('theme', m.name);

  /// Last float the network reported, in pesewas.
  int? get float => _p.getInt('float');
  DateTime? get floatUpdatedAt {
    final ms = _p.getInt('float_at');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// The balance turned out wrong: unknown until the next check.
  void clearFloat() {
    _p.remove('float');
    _p.remove('float_at');
  }

  void setFloat(int pesewas, DateTime at) {
    _p.setInt('float', pesewas);
    _p.setInt('float_at', at.millisecondsSinceEpoch);
  }

  /// Airtime on the agent SIM at the last *124# check, in pesewas, less any
  /// bundles paid with it since.
  int? get airtimeLeft => _p.getInt('airtime_left');
  DateTime? get airtimeLeftAt {
    final ms = _p.getInt('airtime_left_at');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  void setAirtimeLeft(int pesewas, DateTime at) {
    _p.setInt('airtime_left', pesewas);
    _p.setInt('airtime_left_at', at.millisecondsSinceEpoch);
  }

  void clearAirtimeLeft() {
    _p.remove('airtime_left');
    _p.remove('airtime_left_at');
  }

  /// The agent's own number and regular amount (pesewas) for Top up airtime.
  String? get ownNumber => _p.getString('own_number');
  set ownNumber(String? v) => v == null ? _p.remove('own_number') : _p.setString('own_number', v);
  int? get topUpAmount => _p.getInt('top_up_amount');
  set topUpAmount(int? v) => v == null ? _p.remove('top_up_amount') : _p.setInt('top_up_amount', v);

  /// The question for them is not asked again until then ("Later").
  DateTime? get topUpAskSnoozedUntil {
    final ms = _p.getInt('top_up_ask_until');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  set topUpAskSnoozedUntil(DateTime? v) =>
      v == null ? _p.remove('top_up_ask_until') : _p.setInt('top_up_ask_until', v.millisecondsSinceEpoch);

  /// Deleting or exporting history asks for the phone's fingerprint, face
  /// or screen-lock PIN.
  bool get historyLock => _p.getBool('history_lock') ?? false;
  set historyLock(bool v) => _p.setBool('history_lock', v);

  /// The "protect your history" reminder is hidden until then ("Later").
  DateTime? get lockReminderSnoozedUntil {
    final ms = _p.getInt('lock_reminder_until');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  set lockReminderSnoozedUntil(DateTime? v) =>
      v == null ? _p.remove('lock_reminder_until') : _p.setInt('lock_reminder_until', v.millisecondsSinceEpoch);

  /// The "set your limits" card on Home is hidden until then ("Later").
  DateTime? get limitsReminderSnoozedUntil {
    final ms = _p.getInt('limits_reminder_until');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  set limitsReminderSnoozedUntil(DateTime? v) =>
      v == null ? _p.remove('limits_reminder_until') : _p.setInt('limits_reminder_until', v.millisecondsSinceEpoch);

  DateTime? _time(String key) {
    final ms = _p.getInt(key);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  void _setTime(String key, DateTime? v) => v == null ? _p.remove(key) : _p.setInt(key, v.millisecondsSinceEpoch);

  /// The first-install guide (Ben, 2 Jan): the step it is on, 0 when it is
  /// not running. Unset only before setup was ever finished.
  int? get guideStep => _p.getInt('guide_step');
  set guideStep(int? v) => v == null ? _p.remove('guide_step') : _p.setInt('guide_step', v);

  /// When the guide was last finished or skipped.
  DateTime? get guideDoneAt => _time('guide_done_at');
  set guideDoneAt(DateTime? v) => _setTime('guide_done_at', v);

  /// Last time the agent checked each balance with Check (a transaction
  /// that moves the balance doesn't count).
  DateTime? get moneyCheckedAt => _time('money_checked_at');
  set moneyCheckedAt(DateTime? v) => _setTime('money_checked_at', v);
  DateTime? get airtimeCheckedAt => _time('airtime_checked_at');
  set airtimeCheckedAt(DateTime? v) => _setTime('airtime_checked_at', v);

  /// The morning reminder is put off until then ("Later").
  DateTime? get morningSnoozedUntil => _time('morning_until');
  set morningSnoozedUntil(DateTime? v) => _setTime('morning_until', v);

  /// Ids of the ready-made transactions on Home, in the order added.
  List<String> get shortcuts => _p.getStringList('shortcuts') ?? const [];
  set shortcuts(List<String> v) => _p.setStringList('shortcuts', v);

  /// Limits in pesewas (null = off): airtime, and money transactions
  /// (cash-in, cash-out, to agent).
  int? get airtimeLimit => _p.getInt('limit_airtime');
  set airtimeLimit(int? v) => v == null ? _p.remove('limit_airtime') : _p.setInt('limit_airtime', v);

  /// The agent tapped "Skip for now" on the limits step (Ben, 30 Dec:
  /// limits are no longer required to use the app).
  bool get limitsSkipped => _p.getBool('limits_skipped') ?? false;
  set limitsSkipped(bool v) => _p.setBool('limits_skipped', v);

  int? get moneyLimit => _p.getInt('limit_money');
  set moneyLimit(int? v) => v == null ? _p.remove('limit_money') : _p.setInt('limit_money', v);

  /// Last time a flow ran, and whether it went through the menus fine.
  String? flowLastRun(String id) => _p.getString('flow_run_$id');
  void setFlowLastRun(String id, String note) => _p.setString('flow_run_$id', note);
}
