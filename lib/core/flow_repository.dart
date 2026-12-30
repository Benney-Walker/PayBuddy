import 'package:flutter/services.dart';

import 'flow_script.dart';
import 'models.dart';
import 'rules.dart';

/// Extra scripts for a type that has more than one MTN path. Midnight bundle:
/// exactly GH₵ 3 picks MTN's fixed bundle, which has no amount screen.
const kExtraFlows = {
  TxnType.midnightBundle: ['midnight_bundle_fixed'],
  TxnType.midnightBundleAirtime: ['midnight_bundle_airtime_fixed'],
};

/// The fixed flow scripts, built into the app. Agents can't edit or import
/// flows: when MTN changes a menu, the scripts in assets/flows are updated
/// and a new app version is released.
class FlowRepository {
  FlowRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<String, FlowScript> _builtIn = {};

  Future<void> load() async {
    for (final id in [for (final t in TxnType.values) t.id, for (final more in kExtraFlows.values) ...more]) {
      _builtIn[id] = FlowScript.parse(await _bundle.loadString('assets/flows/$id.json'));
    }
  }

  /// The type's main script.
  FlowScript forType(TxnType t) => _builtIn[t.id]!;

  /// The script that runs [t] for [amount].
  FlowScript forRun(TxnType t, {int? amount}) =>
      t.isMidnight && amount == kMidnightFixed ? _builtIn[kExtraFlows[t]!.first]! : forType(t);

  /// Every script of [t]: the main one first.
  List<FlowScript> allFor(TxnType t) => [
    forType(t),
    for (final id in kExtraFlows[t] ?? const <String>[]) _builtIn[id]!,
  ];

  /// Every script, in the order Settings lists them.
  List<FlowScript> get all => [for (final t in TxnType.values) ...allFor(t)];

  FlowScript byId(String id) => _builtIn[id]!;
}
