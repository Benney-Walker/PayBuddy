import 'package:flutter/services.dart';

import 'flow_script.dart';
import 'models.dart';
import 'settings_store.dart';

/// Gives the flow script for each transaction type: the agent's own version
/// if they imported or edited one, else the one built into the app.
class FlowRepository {
  FlowRepository(this._settings, {AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final SettingsStore _settings;
  final AssetBundle _bundle;
  final Map<String, FlowScript> _builtIn = {};

  Future<void> load() async {
    for (final t in TxnType.values) {
      _builtIn[t.id] = FlowScript.parse(await _bundle.loadString('assets/flows/${t.id}.json'));
    }
  }

  FlowScript builtIn(TxnType t) => _builtIn[t.id]!;

  FlowScript forType(TxnType t) {
    final custom = _settings.flowOverride(t.id);
    if (custom != null) {
      try {
        return FlowScript.parse(custom);
      } on FormatException {
        // A broken custom script falls back to the built-in one.
      }
    }
    return builtIn(t);
  }

  bool isCustom(TxnType t) => _settings.flowOverride(t.id) != null;

  /// Checks and saves a script. Throws [FormatException] with a message
  /// for the agent when it is not valid, or is for another flow.
  Future<FlowScript> save(TxnType t, String json) async {
    final script = FlowScript.parse(json);
    if (script.id != t.id) {
      throw FormatException('This file is the "${script.name}" flow, not ${t.label}.');
    }
    await _settings.setFlowOverride(t.id, script.encode());
    return script;
  }

  Future<void> reset(TxnType t) => _settings.setFlowOverride(t.id, null);
}
