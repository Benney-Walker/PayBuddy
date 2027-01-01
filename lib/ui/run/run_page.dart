import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../core/ussd_engine.dart';
import '../../state/app_state.dart';
import '../../state/txn_run.dart';
import '../../theme/app_theme.dart';
import '../form/txn_form_page.dart';
import '../result/result_page.dart';
import '../permission_prompt.dart';
import '../widgets.dart';

/// Starts a transaction and shows the running overlay. With [replaceRoute]
/// the overlay replaces the current page (the form), so Done on the result
/// goes back to Home.
Future<void> runTransaction(
  BuildContext context,
  TxnType type, {
  String number = '',
  int? amount,
  String? reference,
  bool replaceRoute = false,
}) async {
  final app = context.read<AppState>();
  if (app.missingPermission) {
    await showPermissionPrompt(context);
    return;
  }
  final run = app.start(type, number: number, amount: amount, reference: reference);
  final route = MaterialPageRoute<void>(builder: (_) => RunPage(run: run));
  final nav = Navigator.of(context);
  replaceRoute ? await nav.pushReplacement(route) : await nav.push(route);
}

/// Page 4: shown behind the phone's own USSD pop-up while the app works
/// through the menus.
class RunPage extends StatefulWidget {
  const RunPage({super.key, required this.run});
  final TxnRun run;

  @override
  State<RunPage> createState() => _RunPageState();
}

class _RunPageState extends State<RunPage> {
  bool _left = false;

  @override
  void initState() {
    super.initState();
    widget.run.addListener(_onChange);
  }

  @override
  void dispose() {
    widget.run.removeListener(_onChange);
    super.dispose();
  }

  Future<void> _onChange() async {
    final run = widget.run;
    final s = run.state;
    if (_left) return;
    if (s is EngineFinished) {
      _left = true;
      await run.saved.future;
      if (!mounted) return;
      final r = run.record!;
      if (r.type == TxnType.airtimeLeft && r.status == TxnStatus.done) {
        // Nothing for the agent to do: Home shows the airtime left.
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(SnackBar(content: Text('Airtime balance: ${formatCedis(r.amount!)}')));
        return;
      }
      if (r.note == kMomoPromptNote) {
        // Data bundle (Ben, 29 Dec): back to normal straight away. MTN's own
        // prompt takes the PIN, and Home asks later whether it went through.
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Request sent. Approve the Mobile Money prompt with your PIN.')),
        );
        return;
      }
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ResultPage(record: r)));
    } else if (s is EngineStopped && s.byAgent) {
      // The agent cancelled: nothing to show, go back where they were.
      _left = true;
      _back();
    }
  }

  void _back() {
    final run = widget.run;
    final nav = Navigator.of(context);
    if (run.type.isCheck) {
      nav.pop();
    } else {
      nav.pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              TxnFormPage(initialType: run.type, number: run.number, amount: run.amount, reference: run.reference),
        ),
      );
    }
  }

  void _tryAgain() {
    final run = widget.run;
    runTransaction(
      context,
      run.type,
      number: run.number,
      amount: run.amount,
      reference: run.reference,
      replaceRoute: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: widget.run,
      builder: (context, _) => PopScope(
        canPop: widget.run.state is EngineStopped,
        child: Scaffold(
          backgroundColor: dark ? const Color(0xFF2A2A2A) : const Color(0xFFE9E9E9),
          body: Container(
            color: const Color(0x73000000),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                child: switch (widget.run.state) {
                  EngineRunning() => _RunningCard(run: widget.run),
                  EngineHandoff(:final customerName) => _HandoffCard(run: widget.run, name: customerName),
                  EngineAwaitingResult(:final customerName) => _HandoffCard(
                    run: widget.run,
                    name: customerName,
                    waiting: true,
                  ),
                  EngineStopped s => _StoppedCard(run: widget.run, stop: s, onBack: _back, onTryAgain: _tryAgain),
                  EngineFinished() => const SizedBox.shrink(),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _summary(TxnRun run) =>
    run.type.isCheck ? '${run.type.label} · ${run.app.simLabel}' : '${run.type.label} · ${formatNumber(run.number)}';

class _Card extends StatelessWidget {
  const _Card({required this.child, this.color});
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    elevation: 8,
    shadowColor: Colors.black54,
    color: color ?? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E1E1E) : Colors.white),
    borderRadius: BorderRadius.circular(20),
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );
}

class _RunningCard extends StatelessWidget {
  const _RunningCard({required this.run});
  final TxnRun run;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final labels = run.labels;
    final current = run.currentStep;
    return Semantics(
      liveRegion: true,
      child: _Card(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_summary(run), style: TextStyle(fontSize: 13, color: c.muted)),
                      if (run.amount != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          formatCedis(run.amount!),
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Pill('Step ${current + 1} of ${labels.length}', bg: c.tint, fg: c.accentText),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < labels.length; i++)
              _StepLine(label: labels[i], done: i < current, current: i == current),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text("Please don't tap the screen", style: TextStyle(fontSize: 13, color: c.muted)),
                ),
                OutlinedButton(
                  onPressed: run.cancel,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepLine extends StatelessWidget {
  const _StepLine({required this.label, required this.done, required this.current});
  final String label;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ring = done ? c.ok : (current ? kYellow : c.outline);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? c.ok : Colors.transparent,
              border: Border.all(color: ring, width: 2),
            ),
            child: done ? const Icon(Icons.check, size: 13, color: Colors.white) : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                color: done || current ? c.text : c.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HandoffCard extends StatelessWidget {
  const _HandoffCard({required this.run, required this.name, this.waiting = false});
  final TxnRun run;
  final String? name;
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final balance = run.type.isCheck;
    // MTN shows no name for airtime or a payment to another agent: the
    // agent checks the number instead.
    final airtime = run.type == TxnType.airtime || run.type == TxnType.toAgent || run.type.isBundle;
    final title = waiting
        ? "Waiting for the network's answer…"
        : balance
        ? 'Your turn: enter your PIN'
        : airtime
        ? 'Your turn: check the number, then enter your PIN'
        : 'Your turn: check the name, then enter your PIN';
    const ink = kOnYellow;
    return Semantics(
      liveRegion: true,
      child: _Card(
        color: kYellow,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: ink),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  waiting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: ink),
                        )
                      : const Icon(Icons.person_search_outlined, color: ink, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              if (!balance) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: const Color(0xB3FFFFFF), borderRadius: BorderRadius.circular(14)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        run.type == TxnType.toAgent
                            ? 'Paying agent'
                            : airtime
                            ? 'Airtime to'
                            : 'Customer name from the network',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF4A3B00)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        airtime ? formatNumber(run.number) : name ?? 'Read the name on the pop-up',
                        style: TextStyle(fontSize: name == null && !airtime ? 18 : 24, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        airtime
                            ? formatCedis(run.amount ?? 0)
                            : '${formatNumber(run.number)} · ${formatCedis(run.amount ?? 0)}',
                        style: const TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ] else if (!waiting) ...[
                const SizedBox(height: 6),
                const Text('Type your PIN in the pop-up and tap Send.', style: TextStyle(fontSize: 14)),
              ],
              if (waiting) ...[
                // Never leave the agent stuck: the network may not answer.
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        balance ? 'No answer? Close and try again.' : 'No answer? Close and check it in History.',
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: run.cancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ink,
                        side: const BorderSide(color: ink, width: 1.5),
                        minimumSize: const Size(0, 44),
                      ),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ],
              if (!waiting) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        balance
                            ? 'Changed your mind? Cancel now.'
                            : airtime
                            ? 'Wrong number or amount? Cancel now. No money moves.'
                            : 'Wrong name? Cancel now. No money moves.',
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: run.cancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ink,
                        side: const BorderSide(color: ink, width: 1.5),
                        minimumSize: const Size(0, 44),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StoppedCard extends StatelessWidget {
  const _StoppedCard({required this.run, required this.stop, required this.onBack, required this.onTryAgain});
  final TxnRun run;
  final EngineStopped stop;
  final VoidCallback onBack;
  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // Paid by airtime: there is no PIN to speak of.
    final airtimeLow = stop.reason == kAirtimeTooLowReason;
    return Semantics(
      liveRegion: true,
      child: _Card(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconBadge(icon: Icons.close, bg: c.errBg, fg: c.err, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    stop.networkProblem
                        ? 'Network problem'
                        : airtimeLow
                        ? 'Airtime too low'
                        : 'Stopped at step ${stop.step + 1}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              airtimeLow || run.type == TxnType.airtimeLeft
                  ? stop.reason
                  : '${stop.reason} It stopped before your PIN, so no money moved.',
              style: TextStyle(fontSize: 14, height: 1.5, color: c.muted),
            ),
            if (stop.screenText.isNotEmpty) ...[const SizedBox(height: 10), RawMessage(stop.screenText)],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onBack,
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                    child: Text(run.type.isCheck ? 'Close' : 'Back to form'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: onTryAgain,
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                    child: const Text('Try again'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
