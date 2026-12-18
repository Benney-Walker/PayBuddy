import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/app.dart';
import 'package:pay_buddy/core/flow_repository.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/momo_sms.dart';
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
  @override
  UssdDriver driverFor(int? slot) => lastDriver = FakeUssd(slot);

  bool sms = false;
  final inbox = <SmsMessage>[];
  final smsArrived = StreamController<void>.broadcast();
  @override
  Future<bool> hasSmsPermission() async => sms;
  @override
  Future<bool> requestSmsPermission() async => sms = grantOnRequest;
  @override
  Future<List<SmsMessage>> readMomoSms(DateTime since) async =>
      inbox.where((m) => m.at.isAfter(since)).toList()..sort((a, b) => a.at.compareTo(b.at));
  @override
  Stream<void> get momoSmsArrived => smsArrived.stream;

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
  void closed() => _c.add(const UssdScreen.closed());

  @override
  Stream<UssdScreen> get screens => _c.stream;
  @override
  Future<void> dial(String code) async => dialled = code;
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
Future<AppState> makeApp(FakePhone phone, {Map<String, Object> prefs = const {}, DateTime? now}) async {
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
  'sim_slot': 0,
  'sim_label': 'SIM 1 · MTN',
  'float': 425000,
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
