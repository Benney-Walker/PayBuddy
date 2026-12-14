import 'dart:convert';

/// A preconfigured USSD flow, loaded from JSON (assets/flows/*.json or an
/// imported file). See docs/FLOW_SCRIPTS.md for the format.
class FlowScript {
  FlowScript({
    required this.id,
    required this.name,
    required this.dial,
    required this.steps,
    this.version = 1,
    this.updated,
    this.placeholder = false,
  }) {
    final pauses = steps.where((s) => s.pause).length;
    if (pauses != 1 || !steps.last.pause) {
      throw const FormatException(
          'A flow needs exactly one pause step, and it must be the last step. '
          'The app never types the PIN.');
    }
    if (!RegExp(r'^[*#0-9]+#$').hasMatch(dial)) {
      throw FormatException('"$dial" is not a USSD code like *171#');
    }
  }

  final String id;
  final String name;

  /// Code dialled to start, e.g. *171#.
  final String dial;
  final List<FlowStep> steps;
  final int version;

  /// When the script was last changed (yyyy-mm-dd), shown in Settings.
  final String? updated;

  /// True while the menu texts are guesses that still need checking on a
  /// real *171# session.
  final bool placeholder;

  /// Labels for the running overlay: the dial step, then one per step.
  List<String> get progressLabels =>
      ['Dialling $dial', ...steps.map((s) => s.label)];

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
      steps: [
        for (final s in steps) FlowStep.fromJson(Map<String, dynamic>.from(s as Map)),
      ],
    );
  }

  factory FlowScript.parse(String source) =>
      FlowScript.fromJson(jsonDecode(source) as Map<String, dynamic>);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'version': version,
        if (updated != null) 'updated': updated,
        if (placeholder) 'placeholder': true,
        'dial': dial,
        'steps': steps.map((s) => s.toJson()).toList(),
      };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  FlowScript copyWith({List<FlowStep>? steps, int? version, String? updated, bool? placeholder}) =>
      FlowScript(
        id: id,
        name: name,
        dial: dial,
        steps: steps ?? this.steps,
        version: version ?? this.version,
        updated: updated ?? this.updated,
        placeholder: placeholder ?? this.placeholder,
      );
}

/// One USSD screen the flow expects, and what to do on it.
class FlowStep {
  FlowStep({
    required this.label,
    required this.expect,
    this.reply,
    this.choose,
    this.pause = false,
    this.namePattern,
  }) {
    final actions = [reply != null, choose != null, pause].where((b) => b).length;
    if (actions != 1) {
      throw FormatException(
          'Step "$label" needs exactly one of reply, choose or pause');
    }
    if (expect.isEmpty) {
      throw FormatException('Step "$label" needs at least one expected text');
    }
    if (namePattern != null) RegExp(namePattern!); // throws if invalid
  }

  /// Shown in the running overlay, e.g. "Entering amount".
  final String label;

  /// Every one of these texts must appear on the screen (case and spacing
  /// ignored). If they don't, the flow stops instead of guessing.
  final List<String> expect;

  /// Text to type: may hold {number} and {amount}.
  final String? reply;

  /// Menu option to pick by its words, e.g. "Cash In". The app finds the
  /// option's number on the screen ("3. Cash In") and replies with it.
  final String? choose;

  /// Stop here: the agent checks the name and types the PIN.
  final bool pause;

  /// Regular expression with a group named `name` that finds the customer's
  /// name on the pause screen.
  final String? namePattern;

  /// Words shown in Settings for the "when" column.
  String get whenText => 'Screen shows "${expect.join('" + "')}"';

  /// Words shown in Settings for the "action" column.
  String get actionText {
    if (pause) return 'Stop. Agent checks name and types PIN';
    if (choose != null) return 'Pick "$choose"';
    return 'Type $reply';
  }

  factory FlowStep.fromJson(Map<String, dynamic> j) {
    final e = j['expect'];
    return FlowStep(
      label: (j['label'] as String?) ?? 'Step',
      expect: e is String ? [e] : [for (final x in (e as List? ?? const [])) x.toString()],
      reply: j['reply'] as String?,
      choose: j['choose'] as String?,
      pause: j['pause'] == true,
      namePattern: j['name'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'expect': expect,
        if (reply != null) 'reply': reply,
        if (choose != null) 'choose': choose,
        if (pause) 'pause': true,
        if (namePattern != null) 'name': namePattern,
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
String normalizeScreen(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

/// True when every expected text is on the screen.
bool screenMatches(String screen, List<String> expect) {
  final n = normalizeScreen(screen);
  return expect.every((e) => n.contains(normalizeScreen(e)));
}

/// Finds the number of the menu option whose words contain [option], in
/// menus written like "1. Transfer Money", "2) Cash In" or "3 Cash Out".
/// Returns null when no line matches.
String? findMenuOption(String screen, String option) {
  final want = normalizeScreen(option);
  for (final line in screen.split(RegExp(r'[\r\n]+'))) {
    final m = RegExp(r'^\s*(\d{1,2})\s*[.):\-]?\s+(.+)$').firstMatch(line);
    if (m != null && normalizeScreen(m.group(2)!).contains(want)) {
      return m.group(1);
    }
  }
  return null;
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
    if (RegExp(r'^(confirm|enter|the|your|pin|account|wallet)\b', caseSensitive: false)
        .hasMatch(name)) {
      continue;
    }
    return name.replaceAll(RegExp(r'\s+'), ' ');
  }
  return null;
}
