import 'package:flutter/services.dart';

import 'flow_script.dart';
import 'models.dart';

/// The fixed flow script for each transaction type, built into the app.
/// Agents can't edit or import flows: when MTN changes a menu, the scripts
/// in assets/flows are updated and a new app version is released.
class FlowRepository {
  FlowRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<String, FlowScript> _builtIn = {};

  Future<void> load() async {
    for (final t in TxnType.runnable) {
      _builtIn[t.id] = FlowScript.parse(await _bundle.loadString('assets/flows/${t.id}.json'));
    }
  }

  FlowScript forType(TxnType t) => _builtIn[t.id]!;
}
