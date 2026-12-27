import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/flow_repository.dart';
import 'core/settings_store.dart';
import 'core/txn_repository.dart';
import 'native/phone.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the status bar and the navigation buttons; both stay
  // visible and take the page's background colour (see systemBarsStyle).
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final settings = await SettingsStore.open();
  final flows = FlowRepository();
  await flows.load();
  final app = AppState(settings: settings, repo: await TxnRepository.open(), flows: flows, phone: NativePhone());
  await app.init();
  runApp(PayBuddyApp(state: app));
}
