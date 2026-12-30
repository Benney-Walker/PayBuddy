import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/rules.dart';
import '../../state/app_state.dart';
import '../widgets.dart';

/// Last setup step: the agent sets both limits. An amount at or above a limit
/// only warns; it never blocks. Ben, 30 Dec: no longer required, so the agent
/// may skip it and still use the app.
class LimitsSetupPage extends StatefulWidget {
  const LimitsSetupPage({super.key});

  @override
  State<LimitsSetupPage> createState() => _LimitsSetupPageState();
}

class _LimitsSetupPageState extends State<LimitsSetupPage> {
  late final _airtime = TextEditingController(text: _start(context.read<AppState>().settings.airtimeLimit));
  late final _money = TextEditingController(text: _start(context.read<AppState>().settings.moneyLimit));

  static String _start(int? pesewas) => pesewas == null ? '' : amountForUssd(pesewas);

  static int? _value(String s) {
    final p = parseAmount(s);
    return p != null && p > 0 ? p : null;
  }

  @override
  void dispose() {
    _airtime.dispose();
    _money.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final airtime = _value(_airtime.text), money = _value(_money.text);

    Widget field(String label, String? help, String hint, TextEditingController ctl, Key key) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextField(
        key: key,
        controller: ctl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: label, helperText: help, prefixText: 'GH₵ ', hintText: hint),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageTitle(
                'Set your limits',
                subtitle: 'PayBuddy warns you when an amount is at or above a limit, to catch typing mistakes.',
                size: 28,
              ),
              const SizedBox(height: 24),
              field('Airtime limit', 'Airtime and all data bundles', '100', _airtime, const Key('setup-limit-airtime')),
              field('Money limit', 'Cash-in, cash-out and to agent', '20000', _money, const Key('setup-limit-money')),
              const SizedBox(height: 8),
              const InfoNote('You can change them any time in Settings > Limits.'),
              const SizedBox(height: 16),
              BigButton(
                'Continue',
                onPressed: airtime == null || money == null
                    ? null
                    : () {
                        app.setAirtimeLimit(airtime);
                        app.setMoneyLimit(money);
                      },
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const Key('setup-limits-skip'),
                onPressed: app.skipLimits,
                style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                child: const Text('Skip for now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
