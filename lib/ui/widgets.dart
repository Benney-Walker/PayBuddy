import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/rules.dart';
import '../theme/app_theme.dart';

const kFooter = 'Independent tool for agents. Not made by or affiliated with MTN.';

/// Page padding used across the app (mockups: 24 px sides).
const kPagePad = EdgeInsets.fromLTRB(24, 16, 24, 24);

/// A soft card on the surface colour (16 px radius).
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.border, this.color});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BoxBorder? border;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? context.c.surface,
      borderRadius: BorderRadius.circular(16),
      border: border,
    ),
    child: child,
  );
}

/// Small capitals heading above a group of buttons.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    label: text,
    excludeSemantics: true,
    child: Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: context.c.muted),
    ),
  );
}

/// Round 40 px icon badge.
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, required this.bg, required this.fg, this.size = 40});
  final IconData icon;
  final Color bg;
  final Color fg;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
    child: Icon(icon, color: fg, size: size * 0.5),
  );
}

/// Small rounded label, e.g. "Can use" / "Not MTN".
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.bg, required this.fg});
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
    child: Text(
      text,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
    ),
  );
}

/// "Step 1 of 3" header with a back button.
class StepHeader extends StatelessWidget {
  const StepHeader(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 0),
    child: Row(
      children: [
        Transform.translate(
          offset: const Offset(-12, 0),
          child: IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back),
            iconSize: 24,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.c.accentText),
        ),
      ],
    ),
  );
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.subtitle, this.size = 26});
  final String title;
  final String? subtitle;
  final double size;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: TextStyle(fontSize: size, height: 1.25, fontWeight: FontWeight.w700),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 8),
        Text(subtitle!, style: TextStyle(fontSize: 15, height: 1.5, color: context.c.muted)),
      ],
    ],
  );
}

/// Colours and arrow for a transaction type.
({IconData icon, String sym, Color bg, Color fg}) typeLook(BuildContext context, TxnType t) {
  final c = context.c;
  return switch (t) {
    TxnType.cashIn => (icon: Icons.south, sym: '↓', bg: c.inBg, fg: c.inFg),
    TxnType.cashOut => (icon: Icons.north, sym: '↑', bg: c.outBg, fg: c.outFg),
    TxnType.airtime => (icon: Icons.phone_android, sym: 'A', bg: c.airBg, fg: c.airFg),
    TxnType.toAgent => (icon: Icons.storefront_outlined, sym: '→', bg: c.agBg, fg: c.agFg),
    TxnType.balance => (icon: Icons.account_balance_wallet_outlined, sym: '₵', bg: c.balBg, fg: c.balFg),
    TxnType.commission => (icon: Icons.monetization_on_outlined, sym: '%', bg: c.balBg, fg: c.balFg),
    TxnType.airtimeLeft => (icon: Icons.phone_android, sym: 'A', bg: c.balBg, fg: c.balFg),
    TxnType.dataBundle || TxnType.dataBundleAirtime => (icon: Icons.swap_vert, sym: 'D', bg: c.airBg, fg: c.airFg),
    TxnType.midnightBundle ||
    TxnType.midnightBundleAirtime => (icon: Icons.nightlight_outlined, sym: 'N', bg: c.airBg, fg: c.airFg),
  };
}

Color statusColor(BuildContext context, TxnStatus s) => switch (s) {
  TxnStatus.done => context.c.ok,
  TxnStatus.failed => context.c.err,
  TxnStatus.needsCheck => context.c.warn,
};

String timeOf(DateTime t) => DateFormat('HH:mm').format(t);

/// One transaction row, as on Home and History.
class TxnRow extends StatelessWidget {
  const TxnRow(this.r, {super.key, this.onTap});
  final TxnRecord r;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = typeLook(context, r.type);
    final c = context.c;
    final name = switch (r.type) {
      TxnType.balance => 'Balance check',
      TxnType.commission => 'Commission check',
      TxnType.airtimeLeft => 'Airtime check',
      TxnType.airtime => 'Airtime ${formatNumber(r.number)}',
      TxnType.dataBundle || TxnType.dataBundleAirtime => 'Data ${formatNumber(r.number)}',
      TxnType.midnightBundle || TxnType.midnightBundleAirtime => 'Midnight ${formatNumber(r.number)}',
      TxnType.toAgent => 'Agent ${formatNumber(r.number)}',
      _ => r.customerName ?? 'Unknown',
    };
    final meta = r.type.isCheck
        ? '${r.simLabel.split(' · ').first} · ${timeOf(r.createdAt)}'
        : '${r.type.label} · ${maskNumber(r.number)} · ${timeOf(r.createdAt)}';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: look.bg, shape: BoxShape.circle),
              child: Text(
                look.sym,
                style: TextStyle(color: look.fg, fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title(name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  r.amount == null ? '—' : formatCedisCompact(r.amount!),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  r.status.label,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: statusColor(context, r.status)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// "AMA MENSAH" -> "Ama Mensah"
  static String _title(String s) => s == s.toUpperCase()
      ? s.toLowerCase().split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ')
      : s;
}

/// Customer name in title case for display.
String displayName(String? name) => name == null ? 'Unknown' : TxnRow._title(name);

/// Key / value line for detail cards.
class KeyValueRow extends StatelessWidget {
  const KeyValueRow(this.k, this.v, {super.key, this.vColor});
  final String k;
  final String v;
  final Color? vColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: TextStyle(fontSize: 15, color: context.c.muted)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: vColor),
          ),
        ),
      ],
    ),
  );
}

/// The network's own words, collapsible.
class RawMessage extends StatelessWidget {
  const RawMessage(this.text, {super.key, this.initiallyExpanded = false});
  final String text;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: Container(
      decoration: BoxDecoration(color: context.c.surface, borderRadius: BorderRadius.circular(14)),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        shape: const RoundedRectangleBorder(),
        title: const Text('Network message', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedAlignment: Alignment.centerLeft,
        children: [
          SelectableText(
            text.isEmpty ? '(no final message received)' : text,
            style: TextStyle(fontSize: 13, height: 1.5, color: context.c.muted, fontFamily: 'monospace'),
          ),
        ],
      ),
    ),
  );
}

/// Yellow filled button, full width.
class BigButton extends StatelessWidget {
  const BigButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(onPressed: onPressed, child: Text(label)),
  );
}

class BigOutlinedButton extends StatelessWidget {
  const BigOutlinedButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(onPressed: onPressed, child: Text(label)),
  );
}

/// Info note with an icon (as at the foot of the setup page).
class InfoNote extends StatelessWidget {
  const InfoNote(this.text, {super.key, this.icon = Icons.info_outline});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: context.c.surface, borderRadius: BorderRadius.circular(12)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: context.c.muted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 13, height: 1.45, color: context.c.muted)),
        ),
      ],
    ),
  );
}

/// The yellow brand mark: a small keypad phone with a check.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: kYellow, borderRadius: BorderRadius.circular(size * 0.3)),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Icon(Icons.dialpad, color: kOnYellow, size: size * 0.55),
        Positioned(
          right: size * 0.1,
          bottom: size * 0.1,
          child: Container(
            width: size * 0.32,
            height: size * 0.32,
            decoration: BoxDecoration(
              color: const Color(0xFF1E7F45),
              shape: BoxShape.circle,
              border: Border.all(color: kYellow, width: 1.5),
            ),
            child: Icon(Icons.check, size: size * 0.22, color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

/// Keeps the number field to [max] digits (spaces don't count, so the
/// formatted "024 123 4567" still fits).
class MaxDigits extends TextInputFormatter {
  const MaxDigits(this.max);
  final int max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '').length;
    return digits > max ? oldValue : newValue;
  }
}
