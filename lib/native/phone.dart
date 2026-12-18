import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/models.dart';
import '../core/momo_sms.dart';
import '../core/ussd_engine.dart';

/// Everything PayBuddy needs from the phone. [NativePhone] talks to the
/// Kotlin side; widget tests use a fake.
abstract class Phone {
  Future<bool> isAccessibilityOn();
  Future<void> openAccessibilitySettings();
  Future<void> openAppSettings();

  Future<bool> hasCallPermission();

  /// The app's version name, taken from `version:` in pubspec.yaml at build
  /// time (e.g. "1.0.0").
  Future<String> appVersion();

  /// Shows the standard Android permission pop-up. Returns true if allowed.
  Future<bool> requestCallPermission();

  Future<List<SimCard>> listSims();

  /// Returns (number, name) or null if the agent backed out.
  Future<({String number, String? name})?> pickContact();

  /// A USSD driver that dials on the SIM in [slot].
  UssdDriver driverFor(int? slot);

  /// Reading SMS is allowed (only MobileMoney's are used, on the phone).
  Future<bool> hasSmsPermission();

  /// Shows the standard Android pop-up. Returns true if allowed.
  Future<bool> requestSmsPermission();

  /// MobileMoney SMS in the inbox received after [since], oldest first.
  Future<List<SmsMessage>> readMomoSms(DateTime since);

  /// Fires when a MobileMoney SMS arrives while the app is open.
  Stream<void> get momoSmsArrived;

  /// Saves a text file where the agent chooses. False if cancelled.
  Future<bool> saveTextFile(String name, String text, String mimeType);

  /// Opens the share sheet with a text file.
  Future<void> shareTextFile(String name, String text, String mimeType);
}

class NativePhone implements Phone {
  static const _method = MethodChannel('paybuddy/native');
  static const _events = EventChannel('paybuddy/ussd');

  late final Stream<UssdScreen> _screens = _events.receiveBroadcastStream().map((e) {
    final m = Map<Object?, Object?>.from(e as Map);
    return UssdScreen(text: (m['text'] as String?) ?? '', hasInput: m['hasInput'] == true);
  }).asBroadcastStream();

  @override
  Future<bool> isAccessibilityOn() async => (await _method.invokeMethod<bool>('isAccessibilityOn')) ?? false;

  @override
  Future<void> openAccessibilitySettings() => _method.invokeMethod('openAccessibilitySettings');

  @override
  Future<void> openAppSettings() => _method.invokeMethod('openAppSettings');

  @override
  Future<bool> hasCallPermission() async => (await _method.invokeMethod<bool>('hasCallPermission')) ?? false;

  @override
  Future<String> appVersion() async => (await _method.invokeMethod<String>('appVersion')) ?? '';

  @override
  Future<bool> requestCallPermission() async => (await _method.invokeMethod<bool>('requestCallPermission')) ?? false;

  @override
  Future<List<SimCard>> listSims() async {
    final list = await _method.invokeListMethod<Object?>('listSims') ?? const [];
    return [for (final m in list) SimCard.fromMap(m as Map<Object?, Object?>)];
  }

  @override
  Future<({String number, String? name})?> pickContact() async {
    final m = await _method.invokeMapMethod<String, Object?>('pickContact');
    if (m == null || m['number'] == null) return null;
    return (number: m['number'] as String, name: m['name'] as String?);
  }

  @override
  UssdDriver driverFor(int? slot) => _NativeDriver(_method, _screens, slot);

  static const _sms = EventChannel('paybuddy/sms');

  @override
  late final Stream<void> momoSmsArrived = _sms.receiveBroadcastStream().map((_) {}).asBroadcastStream();

  @override
  Future<bool> hasSmsPermission() async => (await _method.invokeMethod<bool>('hasSmsPermission')) ?? false;

  @override
  Future<bool> requestSmsPermission() async => (await _method.invokeMethod<bool>('requestSmsPermission')) ?? false;

  @override
  Future<List<SmsMessage>> readMomoSms(DateTime since) async {
    final list =
        await _method.invokeListMethod<Object?>('readMomoSms', {'since': since.millisecondsSinceEpoch}) ?? const [];
    return [
      for (final o in list)
        if (o case Map m)
          SmsMessage(
            body: (m['body'] as String?) ?? '',
            sender: (m['sender'] as String?) ?? '',
            at: DateTime.fromMillisecondsSinceEpoch((m['at'] as num).toInt()),
          ),
    ];
  }

  @override
  Future<bool> saveTextFile(String name, String text, String mimeType) async =>
      await FilePicker.saveFile(fileName: name, bytes: Uint8List.fromList(utf8.encode(text)), mimeType: mimeType) !=
      null;

  @override
  Future<void> shareTextFile(String name, String text, String mimeType) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, name));
    await file.writeAsString(text);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: name,
      ),
    );
  }
}

class _NativeDriver implements UssdDriver {
  _NativeDriver(this._method, this.screens, this._slot);

  final MethodChannel _method;
  final int? _slot;

  @override
  final Stream<UssdScreen> screens;

  @override
  Future<void> dial(String code) => _method.invokeMethod('dial', {'code': code, 'slot': _slot});

  @override
  Future<bool> reply(String text) async => (await _method.invokeMethod<bool>('reply', {'text': text})) ?? false;

  @override
  Future<void> dismiss() => _method.invokeMethod('dismiss');

  @override
  Future<void> end() => _method.invokeMethod('endSession');
}
