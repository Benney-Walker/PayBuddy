import 'dart:async';

import 'flow_script.dart';

/// One USSD pop-up as the Accessibility Service saw it. [text] is the
/// pop-up's message only: the service never reads what is typed in the
/// input box, so a PIN never reaches the app.
class UssdScreen {
  const UssdScreen({required this.text, this.hasInput = false, this.answered}) : cancelled = false;

  /// The pop-up went away without a new one (the agent pressed Send or
  /// Cancel, or the network ended the session). [cancelled] is true when
  /// the button pressed was the pop-up's Cancel.
  const UssdScreen.closed({this.cancelled = false}) : text = '', hasInput = false, answered = null;

  final bool cancelled;

  final String text;
  final bool hasInput;

  /// What the phone already typed in this pop-up from the [UssdAutoReply]
  /// plan, or null when nothing was typed.
  final String? answered;
  bool get isClosed => text.isEmpty;
}

/// One menu answer the phone may type by itself, the moment a pop-up that
/// shows every [expect] text appears. Typing on the phone side skips the
/// trip through Flutter, so menus are answered as fast as they show.
class UssdAutoReply {
  const UssdAutoReply(this.expect, this.reply);
  final List<String> expect;
  final String reply;

  Map<String, Object> toMap() => {'expect': expect, 'reply': reply};
}

/// What the engine needs from the phone. The real one talks to the Kotlin
/// side; tests use a fake.
abstract class UssdDriver {
  /// Every USSD pop-up shown from now on.
  Stream<UssdScreen> get screens;

  /// Dials [code] on the agent SIM. The phone may answer menus from [plan]
  /// by itself, in order; it never answers past the plan.
  Future<void> dial(String code, {List<UssdAutoReply> plan = const []});

  /// Types [text] in the pop-up's box and presses Send.
  Future<bool> reply(String text);

  /// Presses Cancel (or OK) to close the pop-up.
  Future<void> dismiss();

  /// The flow is over: stop watching USSD pop-ups.
  Future<void> end();
}

sealed class EngineState {
  const EngineState();
}

/// Going through the menus. [step] 0 is dialling; step i > 0 is
/// `script.steps[i - 1]`.
class EngineRunning extends EngineState {
  const EngineRunning(this.step);
  final int step;
}

/// The engine stopped typing. The agent checks [customerName] and types the
/// PIN in the phone's own pop-up.
class EngineHandoff extends EngineState {
  const EngineHandoff({required this.customerName, required this.screenText, required this.step});
  final String? customerName;
  final String screenText;
  final int step;
}

/// The agent pressed Send; waiting for the network's last message.
class EngineAwaitingResult extends EngineState {
  const EngineAwaitingResult({this.customerName});
  final String? customerName;
}

/// Stopped before the PIN step, so no money moved.
class EngineStopped extends EngineState {
  const EngineStopped({
    required this.step,
    required this.reason,
    this.screenText = '',
    this.byAgent = false,
    this.networkProblem = false,
  });

  /// The phone couldn't reach MTN, or MTN didn't answer, before the PIN (or
  /// before a bundle's payment). Nothing happened, so it isn't saved (Ben,
  /// 29 Dec).
  final bool networkProblem;

  /// The step that was running, as in [EngineRunning.step].
  final int step;
  final String reason;
  final String screenText;
  final bool byAgent;
}

/// The flow ended after the hand-off. [message] is the network's final
/// message, or empty when none came: then the result must be checked.
class EngineFinished extends EngineState {
  const EngineFinished({required this.message, this.customerName});
  final String message;
  final String? customerName;
}

/// Runs one [FlowScript]: dials, checks each screen is the expected one and
/// sends the step's fixed reply, stops for the agent at the pause step, then waits for the final
/// message.
///
/// Safety rules:
/// * A screen that doesn't match the current step stops the flow. It never
///   guesses.
/// * No answer from the network within [stepTimeout] stops the flow.
/// * Nothing is typed after the pause step.
class UssdEngine {
  UssdEngine({
    required this.script,
    required this.driver,
    required this.values,
    this.stepTimeout = const Duration(seconds: 30),
    this.handoffTimeout = const Duration(minutes: 3),
    this.resultTimeout = const Duration(seconds: 60),
  });

  /// How long to wait for the network's final message once the agent
  /// pressed Send on the PIN pop-up.
  final Duration resultTimeout;

  final FlowScript script;
  final UssdDriver driver;
  final Duration stepTimeout;

  /// How long to wait for the agent's PIN and the network's final message
  /// before giving up and marking the transaction for checking.
  final Duration handoffTimeout;

  /// Values for {placeholders} in replies, e.g. number and amount.
  final Map<String, String> values;

  final _states = StreamController<EngineState>.broadcast();
  EngineState _state = const EngineRunning(0);
  StreamSubscription<UssdScreen>? _sub;
  Timer? _timer;
  int _next = 0; // index into script.steps of the step we wait for
  bool _answered = false; // a reply was typed in this session
  String _lastText = '';
  String? _name;
  String _handoffText = '';
  final _done = Completer<EngineState>();

  EngineState get state => _state;
  Stream<EngineState> get states => _states.stream;

  /// Starts the flow. Completes with [EngineStopped] or [EngineFinished].
  Future<EngineState> run() async {
    _emit(const EngineRunning(0));
    _sub = driver.screens.listen(_onScreen);
    _arm(stepTimeout);
    final code = _fill(script.dial);
    if (code.contains('{')) {
      _stop('The flow script asks for $code, which the app does not have.');
      return _done.future;
    }
    try {
      await driver.dial(code, plan: _plan());
    } catch (e) {
      _stop('The phone could not dial $code: $e');
    }
    return _done.future;
  }

  /// The agent tapped Cancel.
  Future<void> cancel() async {
    if (_done.isCompleted) return;
    if (_state is EngineAwaitingResult) {
      // The PIN may already be sent: we can't call it off any more.
      _finish('');
      return;
    }
    await driver.dismiss();
    _stop('You cancelled.', byAgent: true);
  }

  /// The menu answers before the pause step, for the phone to type by
  /// itself. Nothing at or after the pause is ever in it.
  List<UssdAutoReply> _plan() {
    final out = <UssdAutoReply>[];
    for (final s in script.steps) {
      if (s.pause || s.ends || s.reply == null) break;
      final answer = _fill(s.reply!);
      if (answer.contains('{')) break;
      out.add(UssdAutoReply(s.expect, answer));
    }
    return out;
  }

  String _fill(String template) =>
      template.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => values[m.group(1)!] ?? m.group(0)!);

  Future<void> _onScreen(UssdScreen screen) async {
    if (_done.isCompleted) return;

    final current = _state;
    if (current is EngineHandoff || current is EngineAwaitingResult) {
      _afterHandoff(screen);
      return;
    }

    if (screen.isClosed) {
      // The pop-up closes between our reply and the next menu: ignore that.
      return;
    }
    if (screen.text == _lastText) return; // same pop-up, redrawn
    if (isProgressText(screen.text)) return;
    _lastText = screen.text;

    if (!_answered && !screenMatches(screen.text, script.steps[_next].expect)) {
      // A short-cut dial code (e.g. *171*3*1#) lets the network skip the
      // first menus, so the first screen may be a later step. Only the
      // first screen may skip ahead, and only to a step it matches.
      // A step that takes any screen is never skipped to.
      final later = script.steps.indexWhere(
        (s) => s.expect.isNotEmpty && screenMatches(screen.text, s.expect),
        _next + 1,
      );
      if (later > 0) _next = later;
    }
    final step = script.steps[_next];
    final stepNo = _next + 1;
    if (!screenMatches(screen.text, step.expect)) {
      if (step.ends && _answered && !screen.hasInput && !isMomoTooLowReply(screen.text)) {
        // The payment was already chosen, so MTN may still send its PIN
        // prompt. Never say "no money moved" here: save it for checking.
        await driver.dismiss();
        _finish(screen.text);
        return;
      }
      // Cancel closes the pop-up, which never picks a menu option.
      await driver.dismiss();
      if (isConnectionProblem(screen.text)) {
        _stop(kNetworkProblemReason, screenText: screen.text, networkProblem: true);
        return;
      }
      _stop(
        isNotAgentSimReply(screen.text)
            ? kNotAgentSimReason
            : isMomoTooLowReply(screen.text)
            ? kMomoTooLowReason
            : script.id == 'cash_out' && isCashOutRefusedReply(screen.text)
            ? kCashOutRefusedReason
            : screen.hasInput
            ? 'The menu was not the one expected at this step, so the app stopped instead of guessing.'
            : 'The network said: ${_oneLine(screen.text)}',
        screenText: screen.text,
      );
      return;
    }

    if (step.ends && isAirtimeTooLowReply(screen.text)) {
      // Nothing was bought. Cancel closes MTN's menu; "1" would pay by MoMo.
      await driver.dismiss();
      _stop(kAirtimeTooLowReason, screenText: screen.text);
      return;
    }

    if (step.ends) {
      // MTN took the request, and may send its own PIN prompt. Close this
      // message and let go of the phone before that prompt comes.
      await driver.dismiss();
      _finish(screen.text);
      return;
    }

    if (step.pause) {
      _timer?.cancel();
      _name = extractCustomerName(screen.text, step.namePattern);
      _handoffText = screen.text;
      _emit(EngineHandoff(customerName: _name, screenText: screen.text, step: stepNo));
      _arm(handoffTimeout);
      return;
    }

    final answer = _fill(step.reply!);
    if (answer.contains('{')) {
      await driver.dismiss();
      _stop('The flow script asks for $answer, which the app does not have.');
      return;
    }

    _emit(EngineRunning(stepNo));
    _arm(stepTimeout);
    // Move on before awaiting: the next menu can arrive before reply()
    // returns.
    _next++;
    _answered = true;
    // The phone may have typed it already, from the plan.
    if (screen.answered == answer) return;
    if (screen.answered != null) {
      // Never happens with the same plan; stop rather than type twice.
      await driver.dismiss();
      _stop('The phone typed an answer the app did not expect.', screenText: screen.text);
      return;
    }
    final sent = await driver.reply(answer);
    if (!sent && !_done.isCompleted) {
      await driver.dismiss();
      _stop('The app could not type in the USSD box.', screenText: screen.text);
    }
  }

  void _afterHandoff(UssdScreen screen) {
    if (screen.isClosed) {
      if (_state is EngineHandoff) {
        if (screen.cancelled) {
          // The agent pressed Cancel on the PIN pop-up: no PIN, no money.
          _stop('You cancelled at the PIN step. No money moved.', byAgent: true);
          return;
        }
        // Agent pressed Send. Wait for the network's answer.
        _emit(EngineAwaitingResult(customerName: _name));
        _arm(resultTimeout);
      }
      return;
    }
    // The same pop-up redrawn while the agent types, or the phone's
    // "USSD code running" spinner: ignore it.
    if (screen.text == _handoffText || isProgressText(screen.text)) return;
    driver.dismiss();
    _finish(screen.text);
  }

  void _arm(Duration d) {
    _timer?.cancel();
    _timer = Timer(d, _onTimeout);
  }

  void _onTimeout() {
    if (_done.isCompleted) return;
    if (_state is EngineHandoff || _state is EngineAwaitingResult) {
      _finish('');
      return;
    }
    if (_answered && script.steps[_next].ends) {
      // A bundle's payment was already chosen: MTN may still send its prompt.
      _finish('');
      return;
    }
    driver.dismiss();
    _stop(
      'The network did not answer within ${stepTimeout.inSeconds} seconds. Nothing was saved. Try again.',
      networkProblem: true,
    );
  }

  void _stop(String reason, {String screenText = '', bool byAgent = false, bool networkProblem = false}) {
    if (_done.isCompleted) return;
    final s = _state;
    final step = s is EngineRunning ? s.step : _next;
    _complete(
      EngineStopped(
        step: step,
        reason: reason,
        screenText: screenText,
        byAgent: byAgent,
        networkProblem: networkProblem,
      ),
    );
  }

  void _finish(String message) {
    if (_done.isCompleted) return;
    _complete(EngineFinished(message: message, customerName: _name));
  }

  void _complete(EngineState s) {
    _timer?.cancel();
    _sub?.cancel();
    driver.end();
    _emit(s);
    _done.complete(s);
    _states.close();
  }

  void _emit(EngineState s) {
    _state = s;
    if (!_states.isClosed) _states.add(s);
  }

  /// The phone's own "please wait" pop-ups, which are not menus.
  static bool isProgressText(String text) =>
      text.length < 40 &&
      RegExp(r'ussd code running|running ussd|please wait|sending|loading', caseSensitive: false).hasMatch(text);

  static String _oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Shown when MTN refuses *171# because the SIM is not an agent SIM.
const kNotAgentSimReason =
    'This SIM is not an MTN agent SIM. PayBuddy only works with MTN mobile money agent SIMs, '
    'so MTN refused the request. Use your agent SIM: choose it in Settings > Phone.';

/// MTN's answer to *171# from a customer (non-agent) SIM: "You are not
/// allowed to access this code, please dial *170# to access your MoMo menu."
bool isNotAgentSimReply(String text) {
  final t = normalizeScreen(text);
  return t.contains('not allowed to access this code') || (t.contains('*170#') && t.contains('momo menu'));
}

/// Shown when MTN stops a cash-out before the PIN with a bare "-" (Ben,
/// 26 Dec): the customer hasn't allowed cash out on their phone, or their
/// wallet doesn't hold enough. The run page adds that no money moved.
const kCashOutRefusedReason =
    "Cash-out not possible. The customer hasn't allowed cash out, or doesn't have enough balance.";

/// MTN's whole message is just "-" (with an OK button) in that case.
bool isCashOutRefusedReply(String text) => text.trim() == '-';

/// Shown when a bundle is paid by Mobile Money but the agent's MoMo wallet
/// doesn't hold enough. MTN offers to take airtime instead; the app never
/// picks that and cancels (Ben's photo, 29 Dec).
const kMomoTooLowReason =
    'Your Mobile Money balance is too low to buy this bundle. MTN offered to take airtime instead, '
    'but the app cancelled, so nothing was bought.';

/// MTN's "Your Momo balance is insufficient to buy this bundle press 1 to
/// pay with Airtime. 1. Airtime 0. Cancel", after Mobile Money is chosen.
bool isMomoTooLowReply(String text) {
  final t = normalizeScreen(text);
  return t.contains('balance is insufficient') || (t.contains('insufficient') && t.contains('airtime'));
}

/// Shown when a bundle is paid by airtime but the SIM doesn't hold enough
/// (Ben's photo, 31 Dec: the same for data and midnight bundles).
const kAirtimeTooLowReason =
    'Your airtime is too low to buy this bundle. MTN offered to take Mobile Money instead, '
    'but the app cancelled, so nothing was bought.';

/// MTN's "Your Airtime balance is insufficient to buy this bundle press 1 to
/// pay with Mobile Money 1. Mobile Money 0. Cancel", after Airtime is chosen.
bool isAirtimeTooLowReply(String text) => normalizeScreen(text).contains('airtime balance is insufficient');

/// Shown when the phone couldn't reach MTN before the PIN.
const kNetworkProblemReason = "The phone couldn't reach MTN (bad or no network). Nothing was saved. Try again.";

/// The phone's own error when a USSD request can't get through: "Connection
/// problem or invalid MMI code." on Ben's phone (29 Dec), with an OK button.
/// Other phones word it a little differently.
bool isConnectionProblem(String text) {
  final t = normalizeScreen(text);
  return t.contains('connection problem') ||
      t.contains('invalid mmi') ||
      t.contains('mmi code') ||
      t.contains('network not available') ||
      t.contains('no network') ||
      t.contains('no service');
}
