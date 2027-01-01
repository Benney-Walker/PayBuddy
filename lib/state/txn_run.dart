import 'dart:async';

import 'package:flutter/material.dart';

import '../core/flow_script.dart';
import '../core/models.dart';
import '../core/result_parser.dart';
import '../core/rules.dart';
import '../core/ussd_engine.dart';
import 'app_state.dart';

/// One transaction from dialling to the saved record. The running overlay
/// and result page listen to it.
/// Note on a cash-out that MTN answered with "Waiting for Authorization":
/// the customer still has to approve it on their own phone.
const kWaitingNote =
    'Waiting for the customer to approve on their phone. Check for the network SMS before you pay out, then mark it.';

/// Note on a data bundle once MTN took the request: the PIN goes in MTN's own
/// Mobile Money prompt, which the app doesn't touch.
const kMomoPromptNote =
    'MTN will send a Mobile Money prompt to this phone. Approve it with your PIN, wait for the SMS, then mark it here.';

/// Note on a bundle when MTN's last message, after Mobile Money was chosen,
/// was not the usual "Thank you for your request".
const kBundleUnclearNote =
    "MTN's last message was not the usual one. Check for MTN's Mobile Money prompt and SMS, then mark it here.";

/// Note on a bundle paid by airtime when MTN's answer is not its exact success
/// wording (Ben's photos, 31 Dec): the agent reads and marks it.
const kAirtimeBundleNote =
    "This uses this SIM's airtime, not your MoMo balance. Read MTN's message or SMS, then mark it here.";

/// Note when the connection dropped after the PIN or a bundle's payment.
const kLostAfterPinNote =
    'The connection dropped after the request was sent, so it may have gone through. '
    'Check for the network SMS before you try again, then mark it.';

class TxnRun extends ChangeNotifier {
  TxnRun({required this.app, required this.type, required this.script, this.number = '', this.amount, this.reference});

  final AppState app;
  final TxnType type;
  final FlowScript script;
  final String number;
  final int? amount;

  /// The agent's reference, always there for an agent payment (the form
  /// requires it) and null for everything else.
  final String? reference;

  late final UssdEngine _engine;
  EngineState state = const EngineRunning(0);

  /// Set when the run is over and saved (null for a stop before the PIN).
  TxnRecord? record;
  ParsedResult? parsed;
  bool get isOver => state is EngineStopped || state is EngineFinished;

  /// The record is saved. Pages wait for this before showing the result.
  final saved = Completer<void>();

  List<String> get labels => script.progressLabels;

  void start() {
    _engine = UssdEngine(
      script: script,
      driver: app.phone.driverFor(app.simSlot),
      values: {
        'number': number,
        if (amount != null) 'amount': amountForUssd(amount!),
        'reference': ?cleanReference(reference),
      },
      stepTimeout: Duration(seconds: app.settings.stepTimeoutSeconds),
    );
    _engine.states.listen((s) {
      state = s;
      notifyListeners();
    });
    _engine.run().then(_onEnd);
  }

  Future<void> cancel() => _engine.cancel();

  Future<void> _onEnd(EngineState end) async {
    state = end;
    final at = app.now();
    if (end is EngineStopped) {
      app.settings.setFlowLastRun(script.id, 'Stopped at step ${end.step + 1}');
      // Nothing to keep when the agent cancelled, or the network never got
      // the request through (Ben, 29 Dec: "shouldn't even save it").
      if (!end.byAgent && !end.networkProblem) {
        record = await app.record(
          TxnRecord(
            type: type,
            status: TxnStatus.failed,
            createdAt: at,
            number: number,
            amount: amount,
            reference: cleanReference(reference),
            simLabel: app.simLabel,
            rawMessage: end.screenText,
            note: end.reason == kAirtimeTooLowReason
                ? end.reason
                : 'Stopped at step ${end.step + 1} before the PIN, so no money moved. ${end.reason}',
          ),
        );
      }
    } else if (end is EngineFinished) {
      app.settings.setFlowLastRun(script.id, 'Last run OK');
      // After the PIN (or a bundle's payment) the request may already have
      // reached MTN, so a lost connection is never called a failure.
      final lost = isConnectionProblem(end.message);
      // A bundle paid by airtime is done only on MTN's exact words. The rest of
      // its message is not parsed: a balance in it would be airtime, never the float.
      final p = !lost && type.paidByAirtime && script.isSuccess(end.message)
          ? const ParsedResult(status: TxnStatus.done)
          : lost || type.paidByAirtime
          ? const ParsedResult(status: TxnStatus.needsCheck)
          : app.parser.parse(end.message, type: type, success: script.success);
      parsed = p;
      record = await app.record(
        TxnRecord(
          type: type,
          status: p.status,
          createdAt: at,
          number: number,
          customerName: end.customerName,
          amount: type == TxnType.balance ? p.balance : (type.isCheck ? p.amount : amount),
          txnId: p.txnId,
          balanceAfter: p.balance,
          reference: cleanReference(reference),
          simLabel: app.simLabel,
          rawMessage: end.message,
          note: switch (p.status) {
            TxnStatus.failed => 'The network said: ${p.reason}.',
            TxnStatus.needsCheck when lost => kLostAfterPinNote,
            TxnStatus.needsCheck when script.isPending(end.message) => kWaitingNote,
            TxnStatus.needsCheck when type.paidByAirtime => kAirtimeBundleNote,
            TxnStatus.needsCheck when type.isBundle && screenMatches(end.message, script.steps.last.expect) =>
              kMomoPromptNote,
            TxnStatus.needsCheck when type.isBundle => kBundleUnclearNote,
            _ => null,
          },
        ),
      );
    }
    notifyListeners();
    if (!saved.isCompleted) saved.complete();
  }

  /// Short name for the step being run, from the overlay's step list.
  int get currentStep => switch (state) {
    EngineRunning(:final step) => step,
    EngineHandoff(:final step) => step,
    EngineStopped(:final step) => step,
    _ => labels.length - 1,
  };
}
