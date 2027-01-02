import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ready_made.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../guide/guide.dart';
import '../widgets.dart';

/// Icon shared by every data bundle, here and on Home.
const kBundleIcon = Icons.swap_vert;

/// More: the ready-made transactions the agent can add to Home.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    bool byAirtime(ReadyMade r) => r.type?.paidByAirtime ?? false;
    bool isCheck(ReadyMade r) => r.type?.isCheck ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            const Text('Ready-made transactions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              'Add the ones you use. What you add shows on Home, next to Airtime.',
              style: TextStyle(fontSize: 14, height: 1.45, color: c.muted),
            ),
            const SizedBox(height: 16),
            // Ben's pick, 30 Dec: two sections in one list.
            const GuideTarget(
              id: 'paid-momo',
              child: _GroupTitle(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Paid by MoMo',
                about: 'You approve with your MoMo PIN',
              ),
            ),
            for (final (i, r) in app.readyMade.where((r) => !byAirtime(r) && !isCheck(r)).indexed) ...[
              const SizedBox(height: 8),
              // The guide lights up the first one to show Add.
              i == 0
                  ? GuideTarget(
                      id: 'add',
                      child: _ReadyMadeRow(r, app: app),
                    )
                  : _ReadyMadeRow(r, app: app),
            ],
            const SizedBox(height: 22),
            const GuideTarget(
              id: 'paid-airtime',
              child: _GroupTitle(icon: Icons.phone_android, title: 'Paid by airtime', about: "Uses this SIM's airtime"),
            ),
            for (final r in app.readyMade.where(byAirtime)) ...[const SizedBox(height: 8), _ReadyMadeRow(r, app: app)],
            const SizedBox(height: 22),
            // Ben, 1 Jan: Check commission moved here from the balance card.
            const _GroupTitle(icon: Icons.manage_search, title: 'Checks', about: 'Nothing is paid, no money moves'),
            for (final r in app.readyMade.where(isCheck)) ...[const SizedBox(height: 8), _ReadyMadeRow(r, app: app)],
            const SizedBox(height: 14),
            Text(
              'Each one gets its own button on Home, so add only what you use. Remove one any time from here.',
              style: TextStyle(fontSize: 13, height: 1.4, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({required this.icon, required this.title, required this.about});
  final IconData icon;
  final String title;
  final String about;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        Icon(icon, size: 20, color: c.accentText),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              Text(about, style: TextStyle(fontSize: 13, color: c.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadyMadeRow extends StatelessWidget {
  const _ReadyMadeRow(this.item, {required this.app});
  final ReadyMade item;
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final added = app.isShortcut(item);
    final small = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14)),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
      ),
      backgroundColor: added ? WidgetStatePropertyAll(c.okBg) : null,
      foregroundColor: added ? WidgetStatePropertyAll(c.ok) : null,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          if (item.type?.isCheck ?? false)
            IconBadge(
              icon: typeLook(context, item.type!).icon,
              bg: typeLook(context, item.type!).bg,
              fg: typeLook(context, item.type!).fg,
            )
          else
            IconBadge(
              icon: item.type?.isMidnight ?? false ? Icons.nightlight_outlined : kBundleIcon,
              bg: c.dataBg,
              fg: c.dataFg,
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(item.about, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!item.ready)
            Pill('Coming soon', bg: c.balBg, fg: c.balFg)
          else
            FilledButton.icon(
              key: Key('ready-${item.id}'),
              onPressed: () => app.setShortcut(item, !added),
              style: small,
              icon: Icon(added ? Icons.check : Icons.add, size: 18),
              label: Text(added ? 'Added' : 'Add'),
            ),
        ],
      ),
    );
  }
}
