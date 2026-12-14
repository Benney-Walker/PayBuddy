import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/flow_repository.dart';
import 'core/settings_store.dart';
import 'core/txn_repository.dart';
import 'native/phone.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await SettingsStore.open();
  final flows = FlowRepository(settings);
  await flows.load();
  final app = AppState(settings: settings, repo: await TxnRepository.open(), flows: flows, phone: NativePhone());
  await app.init();
  runApp(PayBuddyApp(state: app));
}
