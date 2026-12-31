import 'dart:convert';

/// A fixed USSD flow built into the app (assets/flows/*.json). Every step
/// sends a fixed reply ("3", "1") or one of the agent's values ({number},
/// {amount}); the app never looks for a menu option by its words. Agents
/// can't change flows: they change with app updates when MTN changes a menu.
/// See docs/FLOW_SCRIPTS.md for the format.
class FlowScript {
  FlowScript({
    required this.id,
    required this.name,
    required this.dial,
    required this.steps,
    this.version = 1,
    this.updated,
    this.placeholder = false,
    this.success = const [],
    this.pending = const [],
  }) {
    final pauses = steps.where((s) => s.pause || s.ends).length;
    if (pauses != 1 || !(steps.last.pause || steps.last.ends)) {
      throw const FormatException(
        'A flow needs exactly one pause step (or one ends step, when the network asks for the PIN '
        'in a separate prompt), and it must be the last step. The app never types the PIN.',
      );
    }
    // {number} and {amount} may be part of the code, as in airtime's
    // *171*22*{amount}*{number}#.
    if (!RegExp(r'^[*#0-9]+#$').hasMatch(dial.replaceAll(RegExp(r'\{(number|amount)\}'), '0'))) {
      throw FormatException('"$dial" is not a USSD code like *171#');
    }
  }

  final String id;
  final String name;

  /// Code dialled to start, e.g. *171#. May hold {number} and {amount}.
  final String dial;
  final List<FlowStep> steps;
  final int version;

  /// When the script was last changed (yyyy-mm-dd), shown in Settings.
  final String? updated;

  /// True while the menu texts are guesses that still need checking on a
  /// real *171# session.
  final bool placeholder;

  /// Words in the network's final message that mean the transaction went
  /// through, e.g. "Receive Cash In made from".
  final List<String> success;

  /// Words in the final message that mean the network is still waiting, e.g.
  /// MTN's "Waiting for Authorization" while the customer approves a
  /// cash-out on their own phone. Saved as Needs check with that note.
  final List<String> pending;

  /// True when [message] holds one of MTN's own [success] phrases.
  bool isSuccess(String message) => success.any((w) => normalizeScreen(message).contains(normalizeScreen(w)));

  /// True when [message] holds one of the [pending] phrases.
  bool isPending(String message) => pending.any((w) => normalizeScreen(message).contains(normalizeScreen(w)));

  /// Labels for the running overlay: the dial step, then one per step.
  List<String> get progressLabels => [
    dial.contains('{') ? 'Dialling ${dial.substring(0, dial.indexOf('{'))}…' : 'Dialling $dial',
    ...steps.map((s) => s.label),
  ];

  factory FlowScript.fromJson(Map<String, dynamic> j) {
    final steps = (j['steps'] as List?) ?? const [];
    if (steps.isEmpty) throw const FormatException('The flow has no steps');
    return FlowScript(
      id: _str(j, 'id'),
      name: _str(j, 'name'),
      dial: _str(j, 'dial'),
      version: (j['version'] as num?)?.toInt() ?? 1,
      updated: j['updated'] as String?,
      placeholder: j['placeholder'] == true,
      success: [for (final x in (j['success'] as List? ?? const [])) x.toString()],
      pending: [for (final x in (j['pending'] as List? ?? const [])) x.toString()],
      steps: [for (final s in steps) FlowStep.fromJson(Map<String, dynamic>.from(s as Map))],
    );
  }

  factory FlowScript.parse(String source) => FlowScript.fromJson(jsonDecode(source) as Map<String, dynamic>);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'version': version,
    if (updated != null) 'updated': updated,
    if (placeholder) 'placeholder': true,
    'dial': dial,
    'steps': steps.map((s) => s.toJson()).toList(),
    if (success.isNotEmpty) 'success': success,
    if (pending.isNotEmpty) 'pending': pending,
  };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());
}

/// One USSD screen the flow expects, and what to do on it.
class FlowStep {
  FlowStep({
    required this.label,
    required this.expect,
    this.reply,
    this.pause = false,
    this.ends = false,
    this.namePattern,
    this.action,
  }) {
    if ([reply != null, pause, ends].where((b) => b).length != 1) {
      throw FormatException('Step "$label" needs exactly one of reply, pause or ends');
    }
    if (pause && expect.isEmpty) {
      throw FormatException('The PIN step "$label" needs the text of its screen');
    }
    if (namePattern != null) RegExp(namePattern!); // throws if invalid
  }

  /// Shown in the running overlay, e.g. "Entering amount".
  final String label;

  /// Safety check: every one of these texts must appear on the screen (case
  /// and spacing ignored), so a number is never typed into the wrong menu.
  /// If they don't, the flow stops. Empty means no check.
  final List<String> expect;

  /// Text to send: a fixed menu number like "3", or {number} / {amount} /
  /// {reference}.
  final String? reply;

  /// Stop here: the agent checks the name and types the PIN.
  final bool pause;

  /// The network's message on this screen ends the flow, and the app lets
  /// go of the phone. Used where MTN asks for the PIN later in its own
  /// Mobile Money prompt (data bundles, Ben 29 Dec): the app never touches
  /// that prompt. With no [expect], any message ends the flow and the agent
  /// checks it (bundles paid by airtime).
  final bool ends;

  /// Regular expression with a group named `name` that finds the customer's
  /// name on the pause screen.
  final String? namePattern;

  /// Own words for Settings, where the usual ones for this step don't fit.
  final String? action;

  /// Words shown in Settings for the "when" column.
  String get whenText => expect.isEmpty ? 'Next screen' : 'Screen shows "${expect.join('" + "')}"';

  /// Words shown in Settings for the "action" column.
  String get actionText {
    if (action != null) return action!;
    if (pause) return 'Stop. Agent checks name and types PIN';
    if (ends && expect.isEmpty) return "Done. Agent checks MTN's answer";
    if (ends) return 'Done. Agent approves the Mobile Money prompt with their PIN';
    return switch (reply) {
      '{number}' => 'Send the customer number',
      '{amount}' => 'Send the amount',
      '{reference}' => 'Send the reference (00 if left empty)',
      _ => 'Send $reply',
    };
  }

  factory FlowStep.fromJson(Map<String, dynamic> j) {
    final e = j['expect'];
    return FlowStep(
      label: (j['label'] as String?) ?? 'Step',
      expect: e is String ? [e] : [for (final x in (e as List? ?? const [])) x.toString()],
      reply: j['reply'] as String?,
      pause: j['pause'] == true,
      ends: j['ends'] == true,
      namePattern: j['name'] as String?,
      action: j['action'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'label': label,
    'expect': expect,
    if (reply != null) 'reply': reply,
    if (pause) 'pause': true,
    if (ends) 'ends': true,
    if (namePattern != null) 'name': namePattern,
    if (action != null) 'action': action,
  };
}

String _str(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v is! String || v.trim().isEmpty) {
    throw FormatException('The flow is missing "$key"');
  }
  return v.trim();
}

/// Lower-case, single-spaced text for matching.
String normalizeScreen(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

/// True when every expected text is on the screen.
bool screenMatches(String screen, List<String> expect) {
  final n = normalizeScreen(screen);
  return expect.every((e) => n.contains(normalizeScreen(e)));
}

/// Finds the customer's name on the pause screen. Tries the step's own
/// pattern first, then common ways networks write it. Returns null when
/// nothing looks like a name.
String? extractCustomerName(String screen, String? pattern) {
  final patterns = [
    ?pattern,
    // "Cash in GHS 200.00 to AMA MENSAH 0241234567"
    r"\bto\s+(?<name>[A-Za-z][A-Za-z .'\-]{1,60}?)\s*(?:\(|\d|\.|,|\n|$)",
    // "Name: AMA MENSAH"
    r"\bname\s*[:\-]\s*(?<name>[A-Za-z][A-Za-z .'\-]{1,60}?)\s*(?:\(|\d|\.|,|\n|$)",
    // "from KWAME BOATENG"
    r"\bfrom\s+(?<name>[A-Za-z][A-Za-z .'\-]{1,60}?)\s*(?:\(|\d|\.|,|\n|$)",
  ];
  for (final p in patterns) {
    final m = RegExp(p, caseSensitive: false).firstMatch(screen);
    if (m == null) continue;
    final name = m.namedGroup('name')?.trim();
    if (name == null || name.length < 2) continue;
    // Skip words that are part of the menu, not a name.
    if (RegExp(r'^(confirm|enter|the|your|pin|account|wallet)\b', caseSensitive: false).hasMatch(name)) {
      continue;
    }
    return name.replaceAll(RegExp(r'\s+'), ' ');
  }
  return null;
}
