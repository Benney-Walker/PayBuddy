import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../widgets.dart';

/// Page 7: Reports. Agreed as a later phase; this tab says so for now.
class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(
            height: 44,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Reports', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            ),
          ),
          const Spacer(),
          Center(
            child: IconBadge(icon: Icons.bar_chart, bg: context.c.tint, fg: context.c.accentText, size: 64),
          ),
          const SizedBox(height: 16),
          const Center(
            child: Text('Reports are coming soon', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 8),
          Text(
            'Daily, weekly and monthly totals and your estimated commission will show here in a later version. Your transactions are already being saved for it.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.45, color: context.c.muted),
          ),
          const Spacer(flex: 2),
        ],
      ),
    ),
  );
}
