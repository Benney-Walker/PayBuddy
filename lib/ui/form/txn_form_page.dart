import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';

/// Page 3: transaction form. Built in M5.
class TxnFormPage extends StatelessWidget {
  const TxnFormPage({super.key, required this.initialType, this.number, this.amount});
  final TxnType initialType;
  final String? number;
  final int? amount;

  @override
  Widget build(BuildContext context) => const Scaffold();
}
