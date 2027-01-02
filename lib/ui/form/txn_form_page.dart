import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../guide/guide.dart';
import '../run/run_page.dart';
import '../widgets.dart';
import 'low_balance_warning.dart';

/// Page 3: the transaction form. Ben, 30 Dec: it is two separate pages, like
/// the two groups on Home. Money has Cash-in, Cash-out and To agent at the
/// top; Airtime & data has Airtime and whatever the agent added from More.
/// [initialType] decides which one opens.
class TxnFormPage extends StatefulWidget {
  const TxnFormPage({super.key, required this.initialType, this.number, this.amount, this.reference});
  final TxnType initialType;

  /// Pre-filled by Repeat / Try again.
  final String? number;
  final int? amount;
  final String? reference;

  @override
  State<TxnFormPage> createState() => _TxnFormPageState();
}

class _TxnFormPageState extends State<TxnFormPage> {
  late TxnType _type = widget.initialType.isCheck ? TxnType.cashIn : widget.initialType;
  late final _number = TextEditingController(text: widget.number == null ? '' : formatNumber(widget.number!));
  late final _amount = TextEditingController(text: widget.amount == null ? '' : amountForUssd(widget.amount!));

  /// Only on To agent: the agent's own reference, required (Ben, 30 Dec).
  late final _reference = TextEditingController(text: widget.reference ?? '');

  /// Continue was tapped without a reference: the field says it is needed.
  bool _referenceAsked = false;

  /// Numbers used before that match what was typed.
  List<KnownNumber> _known = const [];
  int _lookup = 0;

  final _numberFocus = FocusNode();
  final _amountFocus = FocusNode();
  final _referenceFocus = FocusNode();
  late int _digits = _digitCount();

  @override
  void initState() {
    super.initState();
    _number.addListener(() {
      setState(() {});
      _findKnown();
      // Once the 10th digit is typed, move on to Amount so the agent
      // doesn't have to tap it.
      final was = _digits;
      _digits = _digitCount();
      if (was < 10 && _digits == 10 && _numberFocus.hasFocus) {
        _amountFocus.requestFocus();
      }
    });
    _amount.addListener(() => setState(() {}));
    _numberFocus.addListener(() => setState(() {}));
    _reference.addListener(() => setState(() {}));
  }

  int _digitCount() => normalizeNumber(_number.text).length;

  @override
  void dispose() {
    _number.dispose();
    _amount.dispose();
    _reference.dispose();
    _numberFocus.dispose();
    _amountFocus.dispose();
    _referenceFocus.dispose();
    super.dispose();
  }

  /// From 3 typed digits on (Ben, 30 Dec), look up numbers used before so the agent can
  /// tap one instead of typing it all.
  Future<void> _findKnown() async {
    final digits = _number.text.replaceAll(RegExp(r'[^0-9]'), '');
    final ticket = ++_lookup;
    var found = const <KnownNumber>[];
    if (digits.length >= 3) {
      found = await context.read<AppState>().knownNumbers(digits);
      // Already typed in full: nothing left to pick.
      if (found.length == 1 && found.first.number == digits) found = const [];
    }
    if (!mounted || ticket != _lookup) return;
    setState(() => _known = found);
  }

  void _useKnown(KnownNumber k) {
    _number.text = formatNumber(k.number);
    _number.selection = TextSelection.collapsed(offset: _number.text.length);
    _amountFocus.requestFocus();
  }

  Future<void> _pickContact() async {
    final c = await context.read<AppState>().phone.pickContact();
    if (c != null && mounted) {
      _number.text = formatNumber(normalizeNumber(c.number));
      _amountFocus.requestFocus();
    }
  }

  /// The types on this page, in the order of their tiles.
  List<TxnType> _pageTypes(AppState app) {
    if (widget.initialType.isMoney || widget.initialType.isCheck) {
      return const [TxnType.cashIn, TxnType.cashOut, TxnType.toAgent];
    }
    // A Repeat may open a bundle the agent has since taken off Home.
    // A check has no form, so it never gets a box here.
    return {
      TxnType.airtime,
      for (final r in app.shortcuts)
        if (!r.type!.isCheck) r.type!,
      widget.initialType,
    }.toList();
  }

  /// Puts the agent in the Reference field, with the keyboard open.
  void _askReference() {
    setState(() => _referenceAsked = true);
    // Always asked for: after the keyboard's tick key the field still counts
    // as focused, but is about to lose it.
    final had = _referenceFocus.hasFocus;
    _referenceFocus.requestFocus();
    // Focused already, but the keyboard may have been closed.
    if (had) SystemChannels.textInput.invokeMethod<void>('TextInput.show');
  }

  /// Continue starts the run straight away (agents asked for no second
  /// "Start" tap). The agent still checks the name before the PIN.
  /// An amount at or above the agent's limit asks first (see [kLimitBlocks]).
  Future<void> _confirm(String number, int amount, {required bool overFloat}) async {
    // The guide's cash-in is practice: nothing is ever dialled.
    if (context.read<AppState>().guidePractice) return;
    if (_type == TxnType.toAgent && cleanReference(_reference.text) == null) {
      _askReference();
      return;
    }
    final app = context.read<AppState>();
    if (overFloat) {
      final choice = await showLowBalanceWarning(context, float: app.float!);
      if (!mounted) return;
      if (choice == LowBalanceChoice.check) {
        // The form stays underneath, so the agent comes back to it as typed.
        await runTransaction(context, TxnType.balance);
      }
      if (choice != LowBalanceChoice.sendAnyway) return;
    }
    final limit = app.limitFor(_type);
    if (reachesLimit(amount, limit) && !await _limitAlert(amount, limit!)) return;
    if (!mounted) return;
    await runTransaction(
      context,
      _type,
      number: number,
      amount: amount,
      reference: _type == TxnType.toAgent ? cleanReference(_reference.text) : null,
      replaceRoute: true,
    );
  }

  /// True when the agent checked the amount and chose to go on.
  Future<bool> _limitAlert(int amount, int limit) async {
    final which = _type.isMoney ? 'money' : 'airtime';
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('limit-alert'),
        icon: Icon(Icons.warning_amber_rounded, color: ctx.c.warn),
        title: const Text('Over your limit'),
        content: Text(
          '${formatCedis(amount)} is at or above your $which limit of ${formatCedis(limit)}. '
          '${kLimitBlocks ? 'Change the amount, or raise the limit in Settings.' : 'Check the amount before you go on.'}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Change amount')),
          if (!kLimitBlocks)
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
              child: const Text('Continue anyway'),
            ),
        ],
      ),
    );
    return go == true;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;

    final number = normalizeNumber(_number.text);
    final numCheck = checkNumber(number, app.mtnPrefixes);
    final amount = parseAmount(_amount.text);
    final float = app.float;
    // Cash-in, airtime, agent-to-agent and bundles paid by MoMo come off the float.
    final toAgent = _type == TxnType.toAgent;
    final fromFloat =
        _type == TxnType.cashIn || _type == TxnType.airtime || toAgent || (_type.isBundle && !_type.paidByAirtime);
    final overFloat = fromFloat && amount != null && cashInExceedsFloat(amount, float);
    // Airtime's amount is part of the USSD code (*171*22*5*…#), which can't hold a decimal point.
    final airtime = _type == TxnType.airtime;
    final notWhole = airtime && amount != null && amount % 100 != 0;
    // MTN's Flexi bundles: GH₵ 0.03 to 399; midnight bundles up to GH₵ 3
    // (Ben's photos, 29 Dec).
    final bundle = _type.isBundle;
    final range = bundleRange(_type);
    final outOfRange = bundle && amount != null && (amount < range.min || amount > range.max);
    final canContinue = numCheck != NumberCheck.invalid && amount != null && !notWhole && !outOfRange;

    Widget? numberNote;
    if (number.length >= 3 && numCheck == NumberCheck.otherPrefix) {
      numberNote = _Note(
        icon: Icons.warning_amber_rounded,
        text:
            '${number.substring(0, 3)} is not an MTN prefix. If the customer moved their number to MTN, you can still continue.',
        bg: c.warnBg,
        fg: c.warn,
      );
    } else if (numCheck == NumberCheck.mtn) {
      numberNote = Row(
        children: [
          Icon(Icons.check_circle, size: 16, color: c.ok),
          const SizedBox(width: 6),
          Text('MTN number', style: TextStyle(fontSize: 13, color: c.ok)),
        ],
      );
    }

    Widget? amountNote;
    if (notWhole) {
      amountNote = Text('Airtime is sent in whole cedis, like 5 or 10.', style: TextStyle(fontSize: 13, color: c.err));
    } else if (outOfRange) {
      amountNote = Text(
        _type.isMidnight ? 'Midnight bundles are up to GH₵ 3.' : 'Data bundles are GH₵ 0.03 to GH₵ 399.',
        style: TextStyle(fontSize: 13, color: c.err),
      );
    } else if (overFloat) {
      // Allowed: the warning after Continue says it.
      amountNote = null;
    } else if (amount != null && reachesLimit(amount, app.limitFor(_type))) {
      amountNote = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: c.warn),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'At or above your limit of ${formatCedis(app.limitFor(_type)!)}. Check the amount.',
              style: TextStyle(fontSize: 13, height: 1.45, color: c.warn),
            ),
          ),
        ],
      );
    } else if (bundle) {
      amountNote = Text(
        '${_type.isMidnight && amount == kMidnightFixed ? "MTN's GH₵ 3 midnight bundle. " : ''}'
        '${_type.paidByAirtime ? "Paid with this SIM's airtime. Your MoMo balance stays the same." : 'MTN sends a Mobile Money prompt for your PIN after this.'}',
        style: TextStyle(fontSize: 13, color: c.muted),
      );
    } else if (amount != null && float != null) {
      final after = fromFloat ? float - amount : float + amount;
      amountNote = Text('Balance after this: ${formatCedis(after)}', style: TextStyle(fontSize: 13, color: c.muted));
    }

    final types = _pageTypes(app);
    final moneyPage = types.contains(TxnType.cashIn);
    final needsReference = toAgent && _referenceAsked && cleanReference(_reference.text) == null;

    final numBorder = numCheck == NumberCheck.otherPrefix ? c.warn : null;
    final amtBorder = notWhole || outOfRange ? c.err : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          moneyPage ? 'New transaction' : 'Airtime & data',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
      ),
      // The Column sits above the keyboard (the Scaffold shrinks the body
      // when it opens), so Continue stays visible and tappable while typing.
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (app.guidePractice) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          key: const Key('practice'),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(10)),
                          child: const Text(
                            'Practice: nothing is sent',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    // Nothing to choose between until the agent adds a bundle.
                    if (types.length == 1)
                      Row(
                        children: [
                          Icon(typeLook(context, _type).icon, color: typeLook(context, _type).fg),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_type.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      )
                    else
                      _TypeTabs(types: types, selected: _type, onPick: (t) => setState(() => _type = t)),
                    const SizedBox(height: 22),
                    Text(
                      _type == TxnType.toAgent ? 'Agent number' : 'Customer number',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    GuideTarget(
                      id: 'number',
                      child: TextField(
                        key: const Key('number'),
                        controller: _number,
                        focusNode: _numberFocus,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) => _amountFocus.requestFocus(),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')), const MaxDigits(10)],
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: 1),
                        decoration: _fieldDecoration(c, numBorder).copyWith(
                          hintText: '024 123 4567',
                          suffixIcon: IconButton(
                            tooltip: 'Pick from contacts',
                            onPressed: _pickContact,
                            icon: const Icon(Icons.contacts_outlined),
                          ),
                        ),
                      ),
                    ),
                    // Only while the number is being typed, so it never stands
                    // between the agent and the amount.
                    if (_known.isNotEmpty && _numberFocus.hasFocus) ...[
                      const SizedBox(height: 8),
                      // A new list for each search starts at the top.
                      _KnownList(key: ObjectKey(_known), known: _known, onTap: _useKnown),
                    ],
                    if (numberNote != null) ...[const SizedBox(height: 6), numberNote],
                    const SizedBox(height: 22),
                    const Text('Amount', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    GuideTarget(
                      id: 'amount',
                      child: TextField(
                        key: const Key('amount'),
                        controller: _amount,
                        focusNode: _amountFocus,
                        keyboardType: TextInputType.numberWithOptions(decimal: !airtime),
                        // The keyboard's tick key works as Continue (on To agent
                        // it moves on to Reference first).
                        textInputAction: toAgent ? TextInputAction.next : TextInputAction.done,
                        onSubmitted: (_) {
                          if (toAgent) {
                            _referenceFocus.requestFocus();
                          } else if (canContinue) {
                            _confirm(number, amount, overFloat: overFloat);
                          }
                        },
                        inputFormatters: [
                          if (airtime) const _WholeCedis() else FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
                        decoration: _fieldDecoration(c, amtBorder).copyWith(
                          prefixIcon: Padding(
                            padding: const EdgeInsets.only(left: 16, right: 8),
                            child: Text(
                              'GH₵',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: c.muted),
                            ),
                          ),
                          prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                          hintText: airtime ? '0' : '0.00',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GuideTarget(
                      id: 'chips',
                      child: Row(
                        children: [
                          for (final chip in const [50, 100, 200, 500]) ...[
                            if (chip != 50) const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _amount.text = '$chip',
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 44),
                                  padding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Text('$chip'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (amountNote != null) ...[const SizedBox(height: 8), amountNote],
                    if (toAgent) ...[
                      const SizedBox(height: 22),
                      const Text('Reference', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('reference'),
                        controller: _reference,
                        focusNode: _referenceFocus,
                        // Letters, numbers and spaces only: special characters
                        // are blocked (Ben, 22 Dec).
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) {
                          if (canContinue) _confirm(number, amount, overFloat: overFloat);
                        },
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 ]')),
                          LengthLimitingTextInputFormatter(kMaxReference),
                        ],
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w500),
                        decoration: _fieldDecoration(
                          c,
                          needsReference ? c.err : null,
                        ).copyWith(hintText: 'e.g. INV 204'),
                      ),
                      if (needsReference) ...[
                        const SizedBox(height: 6),
                        Text('Type a reference to continue.', style: TextStyle(fontSize: 13, color: c.err)),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: GuideTarget(
                id: 'continue',
                child: BigButton(
                  'Continue',
                  onPressed: canContinue ? () => _confirm(number, amount, overFloat: overFloat) : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(AppColors c, Color? border) {
    final b = border ?? c.outline;
    return InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: b, width: border == null ? 1 : 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: border ?? c.selBorder, width: 2),
      ),
    );
  }
}

/// Airtime is sent in whole cedis: only digits go in. An edit that adds
/// anything else is refused whole, so a pasted "5.50" never becomes 550.
/// Deleting always works, for an amount typed before switching to Airtime.
class _WholeCedis extends TextInputFormatter {
  const _WholeCedis();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final deleting = newValue.text.length < oldValue.text.length && oldValue.text.contains(RegExp(r'[^0-9]'));
    return deleting || !newValue.text.contains(RegExp(r'[^0-9]')) ? newValue : oldValue;
  }
}

/// The page's types as boxes, as in the 1.0.2 release (Ben, 1 Jan: back to
/// the box tabs). Up to four share a row; once a row has four, the next box
/// starts a new row, so every box keeps the same width and nothing scrolls.
class _TypeTabs extends StatelessWidget {
  const _TypeTabs({required this.types, required this.selected, required this.onPick});
  final List<TxnType> types;
  final TxnType selected;
  final ValueChanged<TxnType> onPick;

  static const perRow = 4;
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final across = types.length < perRow ? types.length : perRow;
    // A bundle's box also says how it is paid, so the boxes are taller then.
    final height = types.any((t) => t.isBundle) ? 80.0 : 64.0;
    return LayoutBuilder(
      key: const Key('type-tabs'),
      builder: (context, box) {
        final width = (box.maxWidth - _gap * (across - 1)) / across;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [for (final t in types) SizedBox(width: width, height: height, child: _box(context, c, t))],
        );
      },
    );
  }

  Widget _box(BuildContext context, AppColors c, TxnType t) {
    final on = t == selected;
    final look = typeLook(context, t);
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        key: Key('type-${t.id}'),
        color: on ? c.tint : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: on ? c.selBorder : c.outline, width: on ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onPick(t),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(look.icon, size: 22, color: look.fg),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _name(t),
                    maxLines: 1,
                    style: TextStyle(fontSize: 13, fontWeight: on ? FontWeight.w700 : FontWeight.w600, color: c.text),
                  ),
                ),
                if (t.isBundle) ...[const SizedBox(height: 4), FittedBox(fit: BoxFit.scaleDown, child: _payTag(c, t))],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// As on Home: a bundle is "Data" or "Midnight", and its tag says how it is paid.
  static String _name(TxnType t) => t.isBundle ? t.label.split(' ').first : t.label;

  static Widget _payTag(AppColors c, TxnType t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: BoxDecoration(color: t.paidByAirtime ? c.airBg : kYellow, borderRadius: BorderRadius.circular(9)),
    child: Text(
      t.paidByAirtime ? 'Airtime' : 'MoMo',
      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: t.paidByAirtime ? c.airFg : kOnYellow),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, required this.bg, required this.fg});
  final IconData icon;
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: fg),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 13, height: 1.45, color: fg)),
        ),
      ],
    ),
  );
}

/// Numbers used before that match what was typed; tap one to use it.
/// Three digits can match very many, so the box stays two and a half rows
/// high (the half row shows there is more) and scrolls to all of them.
class _KnownList extends StatefulWidget {
  const _KnownList({super.key, required this.known, required this.onTap});
  final List<KnownNumber> known;
  final ValueChanged<KnownNumber> onTap;

  @override
  State<_KnownList> createState() => _KnownListState();
}

class _KnownListState extends State<_KnownList> {
  static const _maxHeight = 146.0;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      key: const Key('known-numbers'),
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxHeight: _maxHeight),
      child: Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: ListView.separated(
          controller: _scroll,
          // The page around it already leaves room for the system bars.
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          itemCount: widget.known.length,
          separatorBuilder: (_, _) => Divider(height: 1, color: c.line),
          itemBuilder: (_, i) => _row(c, widget.known[i]),
        ),
      ),
    );
  }

  Widget _row(AppColors c, KnownNumber k) => InkWell(
    onTap: () => widget.onTap(k),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.history, size: 20, color: c.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(formatNumber(k.number), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  if (k.name != null)
                    Text(
                      k.name!,
                      style: TextStyle(fontSize: 13, color: c.muted),
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            Icon(Icons.north_west, size: 18, color: c.muted),
          ],
        ),
      ),
    ),
  );
}
