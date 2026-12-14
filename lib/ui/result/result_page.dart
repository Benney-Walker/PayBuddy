import 'package:material_ui/material_ui.dart';

import '../../state/txn_run.dart';

/// Page 5: result. Built in M7.
class ResultPage extends StatelessWidget {
  const ResultPage({super.key, required this.run});
  final TxnRun run;

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: Text('Result')));
}
