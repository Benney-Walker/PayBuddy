import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/models.dart';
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

  /// True when the phone has a screen lock (PIN, pattern, password), which
  /// fingerprint and face unlock need too.
  Future<bool> isDeviceSecure();

  /// Asks for the phone's fingerprint, face or screen-lock PIN. True when
  /// the agent passed.
  Future<bool> authenticate(String title);

  /// Opens the phone's security settings, to set a screen lock.
  Future<void> openSecuritySettings();

  /// A USSD driver that dials on the SIM in [slot].
  UssdDriver driverFor(int? slot);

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
    if (m['cancelled'] == true) return const UssdScreen.closed(cancelled: true);
    return UssdScreen(
      text: (m['text'] as String?) ?? '',
      hasInput: m['hasInput'] == true,
      answered: m['answered'] as String?,
    );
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
  Future<bool> isDeviceSecure() async => (await _method.invokeMethod<bool>('isDeviceSecure')) ?? false;

  @override
  Future<bool> authenticate(String title) async =>
      (await _method.invokeMethod<bool>('authenticate', {'title': title})) ?? false;

  @override
  Future<void> openSecuritySettings() => _method.invokeMethod('openSecuritySettings');

  @override
  UssdDriver driverFor(int? slot) => _NativeDriver(_method, _screens, slot);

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
  Future<void> dial(String code, {List<UssdAutoReply> plan = const []}) => _method.invokeMethod('dial', {
    'code': code,
    'slot': _slot,
    'plan': [for (final p in plan) p.toMap()],
  });

  @override
  Future<bool> reply(String text) async => (await _method.invokeMethod<bool>('reply', {'text': text})) ?? false;

  @override
  Future<void> dismiss() => _method.invokeMethod('dismiss');

  @override
  Future<void> end() => _method.invokeMethod('endSession');
}
