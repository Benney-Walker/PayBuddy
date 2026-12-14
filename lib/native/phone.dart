import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/models.dart';
import '../core/ussd_engine.dart';

/// Everything PayBuddy needs from the phone. [NativePhone] talks to the
/// Kotlin side; widget tests use a fake.
abstract class Phone {
  Future<bool> isAccessibilityOn();
  Future<void> openAccessibilitySettings();
  Future<void> openAppSettings();

  Future<bool> hasCallPermission();

  /// Shows the standard Android permission pop-up. Returns true if allowed.
  Future<bool> requestCallPermission();

  Future<List<SimCard>> listSims();

  /// Returns (number, name) or null if the agent backed out.
  Future<({String number, String? name})?> pickContact();

  /// A USSD driver that dials on the SIM in [slot].
  UssdDriver driverFor(int? slot);
}

class NativePhone implements Phone {
  static const _method = MethodChannel('paybuddy/native');
  static const _events = EventChannel('paybuddy/ussd');

  late final Stream<UssdScreen> _screens = _events
      .receiveBroadcastStream()
      .map((e) {
        final m = Map<Object?, Object?>.from(e as Map);
        return UssdScreen(text: (m['text'] as String?) ?? '', hasInput: m['hasInput'] == true);
      })
      .asBroadcastStream();

  @override
  Future<bool> isAccessibilityOn() async =>
      (await _method.invokeMethod<bool>('isAccessibilityOn')) ?? false;

  @override
  Future<void> openAccessibilitySettings() => _method.invokeMethod('openAccessibilitySettings');

  @override
  Future<void> openAppSettings() => _method.invokeMethod('openAppSettings');

  @override
  Future<bool> hasCallPermission() => Permission.phone.isGranted;

  @override
  Future<bool> requestCallPermission() async => (await Permission.phone.request()).isGranted;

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
  Future<bool> reply(String text) async =>
      (await _method.invokeMethod<bool>('reply', {'text': text})) ?? false;

  @override
  Future<void> dismiss() => _method.invokeMethod('dismiss');

  @override
  Future<void> end() => _method.invokeMethod('endSession');
}
