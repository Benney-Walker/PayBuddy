import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../core/rules.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'form/low_balance_warning.dart';
import 'run/run_page.dart';
import 'widgets.dart';

/// Top up airtime on Home (Ben, 1 Jan): buys the saved amount for the agent's
/// own number with the normal airtime flow, straight to the PIN. Asks for the
/// number and amount first when they aren't saved yet.
Future<void> topUpAirtime(BuildContext context) async {
  final app = context.read<AppState>();
  if (!app.topUpReady) {
    await showTopUpSheet(context, thenTopUp: true);
    if (!context.mounted || !app.topUpReady) return;
  }
  final amount = app.topUpAmount!;
  if (cashInExceedsFloat(amount, app.float)) {
    final choice = await showLowBalanceWarning(context, float: app.float!);
    if (!context.mounted || choice == null) return;
    if (choice == LowBalanceChoice.check) return runTransaction(context, TxnType.balance);
  }
  await runTransaction(context, TxnType.airtime, number: app.ownNumber!, amount: amount);
}

/// The question over Home. Closing it in any way counts as Later.
Future<void> showTopUpSheet(BuildContext context, {bool thenTopUp = false}) async {
  final app = context.read<AppState>();
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      // Stays above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          key: const Key('top-up-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Set up airtime top up', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                'Save these once, and Top up airtime works with one tap.',
                style: TextStyle(fontSize: 14, height: 1.4, color: ctx.c.muted),
              ),
              const SizedBox(height: 18),
              TopUpForm(
                saveLabel: thenTopUp ? 'Save and top up' : 'Save',
                onSaved: () => Navigator.pop(ctx, true),
                onLater: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (saved != true) app.snoozeTopUpAsk();
}

/// Asks over Home until the number and amount are saved.
class TopUpWatcher extends StatefulWidget {
  const TopUpWatcher({super.key, required this.child});
  final Widget child;

  @override
  State<TopUpWatcher> createState() => _TopUpWatcherState();
}

class _TopUpWatcherState extends State<TopUpWatcher> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    // Only while Home is what the agent sees, never over a transaction.
    if (app.askTopUp && !_open && (ModalRoute.isCurrentOf(context) ?? true)) {
      _open = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted && app.askTopUp) await showTopUpSheet(context);
        _open = false;
      });
    }
    return widget.child;
  }
}

/// Settings > Airtime top up.
class TopUpPage extends StatelessWidget {
  const TopUpPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Airtime top up', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: TopUpForm(
          note:
              'Top up airtime buys this amount for your own SIM, from your MoMo balance. '
              'You still enter your PIN. Changing these asks for your fingerprint or phone PIN first.',
          onSaved: () => Navigator.pop(context),
        ),
      ),
    ),
  );
}

/// The agent's number and regular amount, shared by the sheet and Settings.
class TopUpForm extends StatefulWidget {
  const TopUpForm({super.key, required this.onSaved, this.onLater, this.note, this.saveLabel = 'Save'});
  final VoidCallback onSaved;
  final VoidCallback? onLater;
  final String? note;
  final String saveLabel;

  @override
  State<TopUpForm> createState() => _TopUpFormState();
}

class _TopUpFormState extends State<TopUpForm> {
  late final AppState _app = context.read<AppState>();
  late final _number = TextEditingController(text: formatNumber(_app.ownNumber ?? _app.simNumber ?? ''));
  late final _amount = TextEditingController(text: _app.topUpAmount == null ? '' : amountForUssd(_app.topUpAmount!));

  @override
  void dispose() {
    _number.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save(int amount) async {
    final result = await _app.setTopUp(_number.text, amount);
    if (!mounted) return;
    switch (result) {
      case TopUpSave.saved:
        widget.onSaved();
      case TopUpSave.notPassed:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Not changed. Your fingerprint or phone PIN is needed to change these.')),
        );
      case TopUpSave.noScreenLock:
        final open = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Set a screen lock first'),
            content: const Text(
              'Changing your top up number or amount asks for your fingerprint or phone PIN, so no one else '
              'can change them. This phone has no screen lock yet. Set one in the phone\'s settings, then '
              'come back and change them.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Open settings')),
            ],
          ),
        );
        if (open == true) await _app.phone.openSecuritySettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final check = checkNumber(_number.text, _app.mtnPrefixes);
    final amount = parseAmount(_amount.text);
    final limit = _app.limitFor(TxnType.airtime);

    Widget label(String s) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(s, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
    );
    Widget warn(String s) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(s, style: TextStyle(fontSize: 13, height: 1.4, color: c.warn)),
    );
    const typed = TextStyle(fontSize: 20, fontWeight: FontWeight.w600);

    final save = BigButton(
      widget.saveLabel,
      onPressed: check == NumberCheck.invalid || amount == null ? null : () => _save(amount),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        label('Your agent number'),
        TextField(
          key: const Key('top-up-number'),
          controller: _number,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')), const MaxDigits(10)],
          onChanged: (_) => setState(() {}),
          style: typed,
          decoration: const InputDecoration(hintText: '024 123 4567'),
        ),
        if (check == NumberCheck.otherPrefix) warn('This is not an MTN prefix. Check that it is your agent number.'),
        const SizedBox(height: 16),
        label('Regular top up amount'),
        TextField(
          key: const Key('top-up-amount'),
          controller: _amount,
          keyboardType: TextInputType.number,
          // Airtime is sent in whole cedis.
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^[0-9]{0,5}'))],
          onChanged: (_) => setState(() {}),
          style: typed,
          decoration: const InputDecoration(prefixText: 'GH₵ ', hintText: 'e.g. 20'),
        ),
        if (amount != null && reachesLimit(amount, limit))
          warn('At or above your airtime limit of ${formatCedis(limit!)}. Check the amount.'),
        if (widget.note != null) ...[
          const SizedBox(height: 14),
          Text(widget.note!, style: TextStyle(fontSize: 14, height: 1.45, color: c.muted)),
        ],
        const SizedBox(height: 20),
        if (widget.onLater == null)
          save
        else
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: widget.onLater,
                  style: TextButton.styleFrom(minimumSize: const Size(0, 52), foregroundColor: c.muted),
                  child: const Text('Later'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: save),
            ],
          ),
      ],
    );
  }
}
