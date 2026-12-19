import 'dart:async';

import 'package:pay_buddy/core/ussd_engine.dart';

/// A scripted phone: each reply is answered with the next screen.
class FakeDriver implements UssdDriver {
  FakeDriver(this.afterDial, [this.afterReplies = const []]);

  /// Screen shown after dialling (null = the network never answers).
  final UssdScreen? afterDial;

  /// Screen shown after each reply, in order.
  final List<UssdScreen?> afterReplies;

  final _c = StreamController<UssdScreen>.broadcast();
  final replies = <String>[];
  String? dialled;
  List<UssdAutoReply> plan = const [];
  int dismissed = 0;

  @override
  Stream<UssdScreen> get screens => _c.stream;

  /// Shows a screen as if the network or the agent caused it.
  void show(UssdScreen s) => _c.add(s);

  @override
  Future<void> dial(String code, {List<UssdAutoReply> plan = const []}) async {
    dialled = code;
    this.plan = plan;
    if (afterDial != null) scheduleMicrotask(() => _c.add(afterDial!));
  }

  @override
  Future<bool> reply(String text) async {
    final i = replies.length;
    replies.add(text);
    if (i < afterReplies.length && afterReplies[i] != null) {
      final next = afterReplies[i]!;
      scheduleMicrotask(() {
        _c.add(const UssdScreen.closed());
        _c.add(next);
      });
    }
    return true;
  }

  @override
  Future<void> dismiss() async => dismissed++;

  bool ended = false;

  @override
  Future<void> end() async => ended = true;
}
