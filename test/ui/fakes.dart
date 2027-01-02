import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/app.dart';
import 'package:pay_buddy/core/flow_repository.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/ready_made.dart';
import 'package:pay_buddy/core/settings_store.dart';
import 'package:pay_buddy/core/txn_repository.dart';
import 'package:pay_buddy/core/ussd_engine.dart';
import 'package:pay_buddy/native/phone.dart';
import 'package:pay_buddy/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A phone for widget tests. USSD pop-ups are pushed by the test.
class FakePhone implements Phone {
  bool accessibility = false;
  bool calls = false;
  bool grantOnRequest = true;
  List<SimCard> sims = const [
    SimCard(slot: 0, carrier: 'MTN', number: '0241114521'),
    SimCard(slot: 1, carrier: 'Telecel', number: '0201231180'),
  ];
  ({String number, String? name})? contact;
  FakeUssd? lastDriver;

  @override
  Future<bool> isAccessibilityOn() async => accessibility;
  @override
  Future<void> openAccessibilitySettings() async {}
  @override
  Future<void> openAppSettings() async {}
  @override
  Future<bool> hasCallPermission() async => calls;
  @override
  Future<String> appVersion() async => '1.2.3';
  @override
  Future<bool> requestCallPermission() async => calls = grantOnRequest;
  @override
  Future<List<SimCard>> listSims() async => sims;
  @override
  Future<({String number, String? name})?> pickContact() async => contact;
  bool secure = true;
  bool passAuth = true;
  int authAsked = 0;
  @override
  Future<bool> isDeviceSecure() async => secure;
  @override
  Future<bool> authenticate(String title) async {
    authAsked++;
    return passAuth;
  }

  @override
  Future<void> openSecuritySettings() async {}
  @override
  UssdDriver driverFor(int? slot) => lastDriver = FakeUssd(slot);

  final saved = <String, String>{};
  final shared = <String, String>{};

  @override
  Future<bool> saveTextFile(String name, String text, String mimeType) async {
    saved[name] = text;
    return true;
  }

  @override
  Future<void> shareTextFile(String name, String text, String mimeType) async => shared[name] = text;
}

class FakeUssd implements UssdDriver {
  FakeUssd(this.slot);
  final int? slot;
  final _c = StreamController<UssdScreen>.broadcast();
  final replies = <String>[];
  String? dialled;
  int dismissed = 0;
  bool ended = false;

  void show(String text, {bool input = true}) => _c.add(UssdScreen(text: text, hasInput: input));
  void closed({bool cancelled = false}) => _c.add(UssdScreen.closed(cancelled: cancelled));

  @override
  Stream<UssdScreen> get screens => _c.stream;
  @override
  Future<void> dial(String code, {List<UssdAutoReply> plan = const []}) async => dialled = code;
  @override
  Future<bool> reply(String text) async {
    replies.add(text);
    return true;
  }

  @override
  Future<void> dismiss() async => dismissed++;
  @override
  Future<void> end() async => ended = true;
}

/// Reads the built-in flow scripts from disk instead of the asset bundle.
class _DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(await File(key).readAsBytes());
}

/// Builds an [AppState] on a fresh in-memory database.
Future<AppState> makeApp(
  FakePhone phone, {
  Map<String, Object> prefs = const {},
  DateTime? now,
  List<ReadyMade> readyMade = kReadyMade,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final settings = SettingsStore(await SharedPreferences.getInstance());
  final flows = FlowRepository(bundle: _DiskBundle());
  await flows.load();
  sqfliteFfiInit();
  final repo = await TxnRepository.open(
    path: inMemoryDatabasePath,
    factory: databaseFactoryFfiNoIsolate,
    singleInstance: false,
  );
  final app = AppState(
    settings: settings,
    repo: repo,
    flows: flows,
    phone: phone,
    readyMade: readyMade,
    clock: now == null ? null : () => now,
  );
  await app.checkPhone();
  await app.refresh();
  return app;
}

/// Prefs for an agent who finished onboarding on SIM 1.
const readyPrefs = <String, Object>{
  'welcome_seen': true,
  'setup_confirmed': true,
  // Both limits are set during setup; high, so other tests never meet them.
  'limit_airtime': 10000000,
  'limit_money': 1000000000,
  'sim_slot': 0,
  'sim_label': 'SIM 1 · MTN',
  'float': 425000,
  // Saved, so the question for them doesn't cover Home in other tests.
  'own_number': '0241114521',
  'top_up_amount': 2000,
  // The morning reminder to check both balances is put off, for the same reason.
  'morning_until': 4102444800000, // 2100
};

FakePhone readyPhone() => FakePhone()
  ..accessibility = true
  ..calls = true;

Future<void> pumpApp(WidgetTester t, AppState app) async {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(PayBuddyApp(state: app));
  await t.pump();
}

/// Scrolls [f] into view, then taps it.
Future<void> tapOn(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}
