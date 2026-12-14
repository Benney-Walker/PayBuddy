import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/flow_script.dart';
import '../../core/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../widgets.dart';

/// The three flow scripts.
class FlowListPage extends StatelessWidget {
  const FlowListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flow scripts', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final t in TxnType.values) ...[
                    if (t != TxnType.values.first) const Divider(),
                    ListTile(
                      minTileHeight: 64,
                      title: Text('${t.label} flow', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(_subtitle(app, t)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FlowPage(type: t))),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (TxnType.values.any((t) => app.flows.forType(t).placeholder))
              const InfoNote(
                'Menu texts marked "Example" are guesses. They must be checked against a real *171# session before agents use them.',
                icon: Icons.warning_amber_rounded,
              ),
          ],
        ),
      ),
    );
  }

  static String _subtitle(AppState app, TxnType t) {
    final s = app.flows.forType(t);
    final parts = [
      'Version ${s.version}',
      if (app.flows.isCustom(t)) 'Your version' else 'Built in',
      if (s.placeholder) 'Example',
    ];
    return parts.join(' · ');
  }
}

/// Page 8b: one flow script, step by step.
class FlowPage extends StatelessWidget {
  const FlowPage({super.key, required this.type});
  final TxnType type;

  Future<void> _import(BuildContext context) async {
    final app = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final text = await app.phone.pickTextFile();
    if (text == null) return;
    try {
      await app.flows.save(type, text);
      app.flowsChanged();
      messenger.showSnackBar(const SnackBar(content: Text('Flow imported')));
    } on FormatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Not imported: ${e.message}')));
    }
  }

  Future<void> _reset(BuildContext context) async {
    final app = context.read<AppState>();
    await app.flows.reset(type);
    app.flowsChanged();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    final script = app.flows.forType(type);
    final lastRun = app.settings.flowLastRun(type.id);
    final updated = script.updated == null
        ? null
        : DateFormat('d MMM').format(DateTime.tryParse(script.updated!) ?? DateTime.now());

    Widget stepRow(int n, String when, String action, {bool pause = false}) => Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: pause ? kYellow : c.tint, shape: BoxShape.circle),
            child: Text(
              '$n',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: pause ? kOnYellow : c.accentText),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(when, style: TextStyle(fontSize: 14, color: c.muted)),
                const SizedBox(height: 1),
                Text(action, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('${type.label} flow', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        actions: [
          if (app.flows.isCustom(type)) TextButton(onPressed: () => _reset(context), child: const Text('Use built-in')),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Version ${script.version}${updated == null ? '' : ' · updated $updated'}',
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ),
                  if (lastRun != null)
                    lastRun == 'Last run OK'
                        ? Pill(lastRun, bg: c.okBg, fg: c.ok)
                        : Pill(lastRun, bg: c.errBg, fg: c.err),
                ],
              ),
              if (script.placeholder) ...[
                const SizedBox(height: 12),
                const InfoNote(
                  'Example menu texts and option numbers. Check them on a real *171# session before agents use this flow.',
                  icon: Icons.warning_amber_rounded,
                ),
              ],
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    stepRow(1, 'Start', 'Dial ${script.dial} on ${app.simLabel.split(' · ').first}'),
                    for (var i = 0; i < script.steps.length; i++) ...[
                      const Divider(),
                      stepRow(
                        i + 2,
                        script.steps[i].whenText,
                        script.steps[i].actionText,
                        pause: script.steps[i].pause,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                "The app checks each menu's text before answering. If the text does not match, it stops instead of guessing.",
                style: TextStyle(fontSize: 13, height: 1.45, color: c.muted),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => _import(context), child: const Text('Import file')),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => FlowEditPage(type: type))),
                      child: const Text('Edit steps'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Action { choose, reply, pause }

class _StepDraft {
  _StepDraft.from(FlowStep s)
    : label = TextEditingController(text: s.label),
      expect = TextEditingController(text: s.expect.join(' + ')),
      value = TextEditingController(text: s.choose ?? s.reply ?? ''),
      action = s.pause ? _Action.pause : (s.choose != null ? _Action.choose : _Action.reply),
      namePattern = s.namePattern;

  _StepDraft.empty()
    : label = TextEditingController(),
      expect = TextEditingController(),
      value = TextEditingController(),
      action = _Action.choose,
      namePattern = null;

  final TextEditingController label;
  final TextEditingController expect;
  final TextEditingController value;
  _Action action;
  final String? namePattern;

  FlowStep build() => FlowStep(
    label: label.text.trim().isEmpty ? 'Step' : label.text.trim(),
    expect: expect.text.split('+').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
    choose: action == _Action.choose ? value.text.trim() : null,
    reply: action == _Action.reply ? value.text.trim() : null,
    pause: action == _Action.pause,
    namePattern: action == _Action.pause ? namePattern : null,
  );

  void dispose() {
    label.dispose();
    expect.dispose();
    value.dispose();
  }
}

/// Edit a flow's steps: what each menu must show and what to answer.
class FlowEditPage extends StatefulWidget {
  const FlowEditPage({super.key, required this.type});
  final TxnType type;

  @override
  State<FlowEditPage> createState() => _FlowEditPageState();
}

class _FlowEditPageState extends State<FlowEditPage> {
  late final FlowScript _script = context.read<AppState>().flows.forType(widget.type);
  late final List<_StepDraft> _steps = _script.steps.map(_StepDraft.from).toList();
  String? _error;

  @override
  void dispose() {
    for (final s in _steps) {
      s.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.read<AppState>();
    try {
      final steps = _steps.map((s) => s.build()).toList();
      for (final s in steps) {
        if ((s.choose ?? s.reply)?.isEmpty == true) {
          throw FormatException('Step "${s.label}" needs an answer.');
        }
      }
      final next = _script.copyWith(
        steps: steps,
        version: _script.version + 1,
        updated: DateFormat('yyyy-MM-dd').format(app.now()),
      );
      await app.flows.save(widget.type, next.encode());
      app.flowsChanged();
      if (mounted) Navigator.pop(context);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Edit ${widget.type.label.toLowerCase()}',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'For each menu, write words the screen must show (join several with +) and what to answer. '
                'Use {number} and {amount} in a typed answer. The last step must be the stop for the PIN.',
                style: TextStyle(fontSize: 13, height: 1.45, color: c.muted),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < _steps.length; i++) ...[
                _StepEditor(
                  n: i + 1,
                  draft: _steps[i],
                  onChanged: () => setState(() => _error = null),
                  onUp: i == 0 ? null : () => setState(() => _steps.insert(i - 1, _steps.removeAt(i))),
                  onDelete: _steps.length <= 1 ? null : () => setState(() => _steps.removeAt(i).dispose()),
                ),
                const SizedBox(height: 12),
              ],
              OutlinedButton.icon(
                onPressed: () => setState(() => _steps.insert(_steps.length - 1, _StepDraft.empty())),
                icon: const Icon(Icons.add),
                label: const Text('Add a step'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: c.err, fontSize: 14)),
              ],
              const SizedBox(height: 20),
              BigButton('Save', onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepEditor extends StatefulWidget {
  const _StepEditor({required this.n, required this.draft, required this.onChanged, this.onUp, this.onDelete});
  final int n;
  final _StepDraft draft;
  final VoidCallback onChanged;
  final VoidCallback? onUp;
  final VoidCallback? onDelete;

  @override
  State<_StepEditor> createState() => _StepEditorState();
}

class _StepEditorState extends State<_StepEditor> {
  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    InputDecoration dec(String label, {String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Step ${widget.n + 1}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton(tooltip: 'Move up', onPressed: widget.onUp, icon: const Icon(Icons.arrow_upward)),
              IconButton(tooltip: 'Delete step', onPressed: widget.onDelete, icon: const Icon(Icons.delete_outline)),
            ],
          ),
          TextField(
            controller: d.label,
            decoration: dec('Name shown while running', hint: 'Choosing Cash-in'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: d.expect,
            onChanged: (_) => widget.onChanged(),
            decoration: dec('Screen must show', hint: 'Cash In'),
          ),
          const SizedBox(height: 10),
          SegmentedButton<_Action>(
            segments: const [
              ButtonSegment(value: _Action.choose, label: Text('Pick option')),
              ButtonSegment(value: _Action.reply, label: Text('Type')),
              ButtonSegment(value: _Action.pause, label: Text('Stop for PIN')),
            ],
            selected: {d.action},
            showSelectedIcon: false,
            onSelectionChanged: (s) {
              setState(() => d.action = s.first);
              widget.onChanged();
            },
          ),
          if (d.action != _Action.pause) ...[
            const SizedBox(height: 10),
            TextField(
              controller: d.value,
              onChanged: (_) => widget.onChanged(),
              decoration: d.action == _Action.choose
                  ? dec('Option words', hint: 'Cash In')
                  : dec('Text to type', hint: '{number}'),
            ),
          ],
        ],
      ),
    );
  }
}
