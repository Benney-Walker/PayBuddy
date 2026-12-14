import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../run/run_page.dart';
import '../widgets.dart';

/// Page 1d: choose the agent SIM, with an optional balance test. Also used
/// from Settings to change the SIM.
class SimPage extends StatefulWidget {
  const SimPage({super.key, this.fromSettings = false});
  final bool fromSettings;

  @override
  State<SimPage> createState() => _SimPageState();
}

class _SimPageState extends State<SimPage> {
  int? _slot;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _slot =
        app.simSlot ??
        app.sims.where((s) => s.looksLikeMtn).map((s) => s.slot).firstOrNull ??
        app.sims.map((s) => s.slot).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    final sims = app.sims;
    final chosen = sims.where((s) => s.slot == _slot).firstOrNull;

    Future<void> test() async {
      app.chooseSim(chosen!);
      await runTransaction(context, TxnType.balance);
    }

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StepHeader(widget.fromSettings ? 'Agent SIM' : 'Step 3 of 3'),
              const SizedBox(height: 18),
              const PageTitle(
                'Choose your agent SIM',
                subtitle: 'Every transaction will be dialled from this SIM. You can change it later in Settings.',
              ),
              const SizedBox(height: 18),
              if (sims.isEmpty)
                const InfoNote(
                  'No SIM found. Check that a SIM is in the phone and that Phone calls permission is on.',
                  icon: Icons.sim_card_alert_outlined,
                ),
              RadioGroup<int>(
                groupValue: _slot,
                onChanged: (v) => setState(() => _slot = v),
                child: Column(
                  children: [
                    for (final s in sims) ...[
                      _SimTile(sim: s, selected: s.slot == _slot, onTap: () => setState(() => _slot = s.slot)),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Test it (optional)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    Text(
                      'Runs a balance check on ${chosen == null ? 'this SIM' : 'SIM ${chosen.slot + 1}'} to make sure everything works. You will type your PIN yourself.',
                      style: TextStyle(fontSize: 14, height: 1.45, color: c.muted),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: chosen != null && app.accessibilityOn && app.callPermission ? test : null,
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                      child: const Text('Check balance'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              BigButton(
                chosen == null ? 'Use this SIM' : 'Use SIM ${chosen.slot + 1}',
                onPressed: chosen == null
                    ? null
                    : () {
                        app.chooseSim(chosen);
                        Navigator.of(context).maybePop();
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SimTile extends StatelessWidget {
  const _SimTile({required this.sim, required this.selected, required this.onTap});
  final SimCard sim;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? kYellow : Colors.transparent, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 16, 12),
          child: Row(
            children: [
              Radio<int>(value: sim.slot, activeColor: c.selBorder),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sim.label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    if (sim.number != null) ...[
                      const SizedBox(height: 2),
                      Text(maskNumber(sim.number!), style: TextStyle(fontSize: 14, color: c.muted)),
                    ],
                  ],
                ),
              ),
              sim.looksLikeMtn ? Pill('Can use', bg: c.okBg, fg: c.ok) : Pill('Not MTN', bg: c.line, fg: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}
