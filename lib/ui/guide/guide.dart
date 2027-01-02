import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

/// The first-install guide (Ben, 2 Jan): the app opens normally, and the
/// guide lights up one real button at a time with a short note beside it.
/// Ben chose the spotlight look: the rest of the screen goes dark.

const kGuideSteps = 12;

/// The step after the last: the "You're ready" card.
const kGuideEnd = kGuideSteps + 1;

/// Lets the guide open its question and close pages from above the pages.
final guideNavigatorKey = GlobalKey<NavigatorState>();

class GuideStep {
  const GuideStep(this.targets, this.title, this.body, {this.tap = false, this.typing = false});

  /// The [GuideTarget] ids to light up, together.
  final List<String> targets;
  final String title;
  final String body;

  /// Moves on when the agent taps the lit button (instead of Next).
  final bool tap;

  /// The lit field can be used (typing in the practice form).
  final bool typing;
}

const guideSteps = <int, GuideStep>{
  1: GuideStep(
    ['money-check'],
    'Check your money balance',
    'Do this every morning, so PayBuddy starts the day with the right balance. Tap Check. You type your PIN yourself.',
    tap: true,
  ),
  2: GuideStep(
    ['money'],
    'Your balance is up to date',
    'It shows here with the time you checked. PayBuddy updates it after each transaction.',
  ),
  3: GuideStep(
    ['airtime-check'],
    'Check your airtime',
    'Tap Check airtime. It takes a few seconds and needs no PIN.',
    tap: true,
  ),
  4: GuideStep(
    ['top-up'],
    'Top up your own airtime',
    'Buys airtime for your own SIM from your MoMo balance, in one tap. You can change the number or amount in Settings.',
  ),
  5: GuideStep(
    ['cash-in'],
    'Cash-in',
    'Tap Cash-in to see how it works. This is practice: nothing is sent.',
    tap: true,
  ),
  6: GuideStep(
    ['number'],
    'Customer number',
    'Type the number or pick it from contacts. Numbers you used before show up as you type. Nothing is sent in the guide.',
    typing: true,
  ),
  7: GuideStep(['amount', 'chips'], 'Amount', 'Type the amount, or tap 50, 100, 200 or 500.', typing: true),
  8: GuideStep(
    ['continue'],
    'Continue',
    "On a real cash-in, PayBuddy dials and answers the menus. It stops at the customer's name: check it, then type your PIN.",
  ),
  9: GuideStep(
    ['cash-out', 'to-agent'],
    'Cash-out and To agent',
    'They work the same way. To agent also asks for a reference.',
  ),
  10: GuideStep(
    ['more'],
    'Airtime and More',
    'Airtime sells to any number, in whole cedis. Tap More to see what else you can add here.',
    tap: true,
  ),
  11: GuideStep(
    ['paid-momo', 'paid-airtime'],
    'Paid by MoMo or by airtime',
    "Paid by MoMo: the bundle comes out of your MoMo balance and MTN asks for your PIN. Paid by airtime: your SIM's "
        'airtime pays, no PIN, and your MoMo balance is not touched.',
  ),
  12: GuideStep(
    ['add'],
    'Add what you use',
    'Tap Add to put it on Home under Custom operations. Check commission is here too.',
  ),
  kGuideEnd: GuideStep(
    ['home'],
    "You're ready",
    'History and Reports keep every transaction. To see this guide again: Settings, Show the guide again.',
  ),
};

/// Marks a real widget the guide can light up. Tapping it moves a "tap"
/// step on.
class GuideTarget extends StatefulWidget {
  const GuideTarget({super.key, required this.id, required this.child});
  final String id;
  final Widget child;

  static final _live = <String, _GuideTargetState>{};

  @override
  State<GuideTarget> createState() => _GuideTargetState();
}

class _GuideTargetState extends State<GuideTarget> {
  @override
  void initState() {
    super.initState();
    GuideTarget._live[widget.id] = this;
  }

  @override
  void didUpdateWidget(GuideTarget old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      if (GuideTarget._live[old.id] == this) GuideTarget._live.remove(old.id);
      GuideTarget._live[widget.id] = this;
    }
  }

  @override
  void dispose() {
    if (GuideTarget._live[widget.id] == this) GuideTarget._live.remove(widget.id);
    super.dispose();
  }

  /// Where it is on screen, or null when the agent can't see it now (another
  /// page or tab is in front).
  Rect? get rect {
    if (!mounted) return null;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return null;
    if (!TickerMode.valuesOf(context).enabled) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _tapped() {
    final app = context.read<AppState>();
    final step = guideSteps[app.guideStep];
    if (app.guideOn && step != null && step.tap && step.targets.contains(widget.id)) {
      // After the button's own tap has started what it does.
      WidgetsBinding.instance.addPostFrameCallback((_) => app.guideGo(app.guideStep + 1));
    }
  }

  @override
  Widget build(BuildContext context) =>
      Listener(behavior: HitTestBehavior.translucent, onPointerUp: (_) => _tapped(), child: widget.child);
}

/// Sits above every page and draws the guide over the one in front.
class GuideLayer extends StatefulWidget {
  const GuideLayer({super.key, required this.child});
  final Widget child;

  @override
  State<GuideLayer> createState() => _GuideLayerState();
}

class _GuideLayerState extends State<GuideLayer> {
  Rect? _hole;
  bool _visible = false;
  int _scrolledFor = -1;
  bool _running = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    // Runs after every frame the app draws anyway (pages sliding, lists
    // scrolling, the keyboard opening), without asking for frames itself,
    // so the phone can rest while the guide waits for a tap.
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      if (_disposed || !_running) return;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && mounted && _running) _measure();
      });
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _measure() {
    final app = context.read<AppState>();
    final step = guideSteps[app.guideStep];
    Rect? hole;
    var visible = false;
    if (app.guideOn && step != null) {
      final rects = [for (final id in step.targets) GuideTarget._live[id]?.rect].whereType<Rect>().toList();
      if (rects.isNotEmpty) {
        visible = true;
        hole = rects.reduce((a, b) => a.expandToInclude(b));
        if (_scrolledFor != app.guideStep) {
          _scrolledFor = app.guideStep;
          final first = GuideTarget._live[step.targets.first];
          if (first != null && app.guideStep != kGuideEnd) {
            Scrollable.maybeOf(first.context) != null
                ? Scrollable.ensureVisible(first.context, alignment: 0.3, duration: const Duration(milliseconds: 250))
                : null;
          }
        }
      }
    }
    if (hole != _hole || visible != _visible) {
      setState(() {
        _hole = hole;
        _visible = visible;
      });
    }
  }

  Future<void> _skip() async {
    final nav = guideNavigatorKey.currentContext;
    if (nav == null) return;
    final app = context.read<AppState>();
    final skip = await showDialog<bool>(
      context: nav,
      builder: (ctx) => AlertDialog(
        title: const Text('Skip the guide?'),
        content: const Text('You can see it again in Settings.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep going')),
          FilledButton(
            key: const Key('guide-skip-yes'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Skip'),
          ),
        ],
      ),
    );
    if (skip == true) {
      guideNavigatorKey.currentState?.popUntil((r) => r.isFirst);
      app.finishGuide();
    }
  }

  void _next(AppState app) {
    final step = app.guideStep;
    // The practice form and More close on the way back to Home.
    if (step == 8 || step == 12) guideNavigatorKey.currentState?.popUntil((r) => r.isFirst);
    if (step >= kGuideEnd) {
      app.finishGuide();
    } else {
      app.guideGo(step + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final running = app.guideOn;
    if (running && !_running) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _running) _measure();
      });
    }
    _running = running;
    if (!running) {
      _hole = null;
      _visible = false;
      _scrolledFor = -1;
    }
    final step = guideSteps[app.guideStep];
    final show = running && _visible && step != null;
    return Stack(
      children: [
        widget.child,
        if (show) Positioned.fill(child: _spotlight(context, app, step)),
      ],
    );
  }

  Widget _spotlight(BuildContext context, AppState app, GuideStep step) {
    final n = app.guideStep;
    final end = n == kGuideEnd;
    final hole = end ? null : _hole!.inflate(6);
    var title = step.title, body = step.body;
    var tryAgain = false;
    if (n == 2 && !app.moneyCheckedToday) {
      title = "That didn't finish";
      body = 'Check your balance again now, or go on and check it later.';
      tryAgain = true;
    }
    // On a replay the balances may already be checked: Next goes on too.
    final canNext = !step.tap || (n == 1 && app.moneyCheckedToday) || (n == 3 && app.airtimeCheckedToday);
    final label = end ? '' : (n >= 6 && n <= 8 ? 'Step $n of $kGuideSteps · Practice' : 'Step $n of $kGuideSteps');
    final c = context.c;
    final card = Material(
      key: const Key('guide-card'),
      color: c.sheet,
      elevation: 8,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label.isNotEmpty)
              Text(
                label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted),
              ),
            if (label.isNotEmpty) const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.text),
            ),
            const SizedBox(height: 4),
            Text(body, style: TextStyle(fontSize: 14, height: 1.4, color: c.text)),
            const SizedBox(height: 6),
            Row(
              children: [
                if (!end)
                  TextButton(
                    key: const Key('guide-skip'),
                    onPressed: _skip,
                    style: TextButton.styleFrom(foregroundColor: c.muted, padding: EdgeInsets.zero),
                    child: const Text('Skip guide'),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      if (tryAgain)
                        TextButton(
                          key: const Key('guide-again'),
                          onPressed: () => app.guideGo(1),
                          child: const Text('Try again'),
                        ),
                      if (step.tap && !canNext)
                        Text(
                          n == 1
                              ? 'Tap Check to try it'
                              : n == 3
                              ? 'Tap Check airtime'
                              : n == 10
                              ? 'Tap More'
                              : 'Tap ${step.title}',
                          textAlign: TextAlign.end,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.accentText),
                        )
                      else
                        FilledButton(
                          key: const Key('guide-next'),
                          onPressed: () => _next(app),
                          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
                          child: Text(end ? 'Done' : 'Next'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return _HoleBarrier(
      hole: step.tap || step.typing ? hole : null,
      child: LayoutBuilder(
        builder: (context, box) {
          final mq = MediaQuery.of(context);
          final top = mq.padding.top + 8;
          final bottom = box.maxHeight - mq.viewInsets.bottom - mq.padding.bottom - 8;
          return Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _DimPainter(hole, kYellow))),
              Positioned.fill(
                child: CustomSingleChildLayout(delegate: _CardPlace(hole, top, bottom), child: card),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Puts the card under the lit area, or above it, whichever has room for
/// the card as it is; with room on neither side, at the bottom of the screen.
class _CardPlace extends SingleChildLayoutDelegate {
  _CardPlace(this.hole, this.top, this.bottom);
  final Rect? hole;
  final double top, bottom;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) =>
      BoxConstraints(minWidth: c.maxWidth - 32, maxWidth: c.maxWidth - 32, maxHeight: max(0, bottom - top));

  @override
  Offset getPositionForChild(Size size, Size card) {
    const gap = 14.0;
    final h = hole;
    if (h == null) return Offset(16, top + (bottom - top - card.height) / 2);
    // Only the part of the lit area on screen counts: a long list can run
    // past the bottom.
    final seen = h.intersect(Rect.fromLTRB(0, top, size.width, bottom));
    final below = bottom - seen.bottom - gap;
    final above = seen.top - top - gap;
    if (below >= card.height && below >= above) return Offset(16, seen.bottom + gap);
    if (above >= card.height) return Offset(16, seen.top - gap - card.height);
    if (below >= card.height) return Offset(16, seen.bottom + gap);
    return Offset(16, bottom - card.height);
  }

  @override
  bool shouldRelayout(_CardPlace old) => old.hole != hole || old.top != top || old.bottom != bottom;
}

class _DimPainter extends CustomPainter {
  _DimPainter(this.hole, this.ring);
  final Rect? hole;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Path()..addRect(Offset.zero & size);
    final dim = Paint()..color = const Color(0xA6000000);
    if (hole == null) {
      canvas.drawPath(all, dim);
      return;
    }
    final lit = RRect.fromRectAndRadius(hole!, const Radius.circular(18));
    canvas.drawPath(Path.combine(PathOperation.difference, all, Path()..addRRect(lit)), dim);
    canvas.drawRRect(
      lit,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = ring,
    );
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole != hole || old.ring != ring;

  @override
  bool hitTest(Offset position) => false;
}

/// Lets taps through only where the lit button is (on steps that use it);
/// everywhere else the guide keeps the page still.
class _HoleBarrier extends SingleChildRenderObjectWidget {
  const _HoleBarrier({required this.hole, required super.child});
  final Rect? hole;

  @override
  _RenderHoleBarrier createRenderObject(BuildContext context) => _RenderHoleBarrier(hole);

  @override
  void updateRenderObject(BuildContext context, _RenderHoleBarrier r) => r.hole = hole;
}

class _RenderHoleBarrier extends RenderProxyBox {
  _RenderHoleBarrier(this.hole);
  Rect? hole;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (child != null && child!.hitTest(result, position: position)) return true;
    final global = localToGlobal(position);
    if (hole != null && hole!.contains(global)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}
