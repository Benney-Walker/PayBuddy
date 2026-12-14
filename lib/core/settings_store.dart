import 'package:material_ui/material_ui.dart';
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

  void setFloat(int pesewas, DateTime at) {
    _p.setInt('float', pesewas);
    _p.setInt('float_at', at.millisecondsSinceEpoch);
  }

  /// A flow script the agent imported or edited, as JSON. Null = use the
  /// built-in one.
  String? flowOverride(String id) => _p.getString('flow_$id');
  Future<void> setFlowOverride(String id, String? json) async =>
      json == null ? _p.remove('flow_$id') : _p.setString('flow_$id', json);

  /// Last time a flow ran, and whether it went through the menus fine.
  String? flowLastRun(String id) => _p.getString('flow_run_$id');
  void setFlowLastRun(String id, String note) => _p.setString('flow_run_$id', note);

  CommissionRate? commission(String typeId) {
    final pct = _p.getDouble('rate_pct_$typeId');
    if (pct == null) return null;
    return CommissionRate(percent: pct, maxPerTxn: _p.getInt('rate_max_$typeId'));
  }

  void setCommission(String typeId, CommissionRate? r) {
    if (r == null) {
      _p.remove('rate_pct_$typeId');
      _p.remove('rate_max_$typeId');
      return;
    }
    _p.setDouble('rate_pct_$typeId', r.percent);
    r.maxPerTxn == null ? _p.remove('rate_max_$typeId') : _p.setInt('rate_max_$typeId', r.maxPerTxn!);
  }
}
