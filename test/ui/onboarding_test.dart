import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  testWidgets('welcome, then setup checklist until all 3 are done', (t) async {
    final phone = FakePhone();
    final app = await t.runAsync(() => makeApp(phone));
    await pumpApp(t, app!);

    expect(find.text('Faster Momo transactions, fewer mistakes'), findsOneWidget);
    expect(find.textContaining('Not made by or affiliated with MTN'), findsOneWidget);
    await tapOn(t, find.text('Get started'));

    expect(find.text('Set up in 3 steps'), findsOneWidget);
    expect(find.text('0 of 3 done'), findsOneWidget);
    FilledButton cont() => t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'));
    expect(cont().onPressed, isNull);

    // The agent switches the service on in Android settings and comes back.
    phone.accessibility = true;
    await t.runAsync(app.checkPhone);
    await t.pump();
    expect(find.text('1 of 3 done'), findsOneWidget);

    await t.runAsync(() async {
      await t.ensureVisible(find.widgetWithText(FilledButton, 'Allow'));
      await t.tap(find.widgetWithText(FilledButton, 'Allow'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pump();
    expect(find.text('2 of 3 done'), findsOneWidget);

    await tapOn(t, find.widgetWithText(FilledButton, 'Choose'));
    expect(find.text('Choose your agent SIM'), findsOneWidget);
    expect(find.text('Can use'), findsOneWidget);
    expect(find.text('Not MTN'), findsOneWidget);
    await tapOn(t, find.text('Use SIM 1'));

    expect(find.text('3 of 3 done'), findsOneWidget);
    expect(cont().onPressed, isNotNull);
    await tapOn(t, find.text('Continue'));
    expect(find.text('Set up in 3 steps'), findsNothing);
  });

  testWidgets('goes back to setup when a permission is turned off', (t) async {
    final phone = readyPhone();
    final app = await t.runAsync(() => makeApp(phone, prefs: readyPrefs));
    await pumpApp(t, app!);
    expect(find.text('Set up in 3 steps'), findsNothing);

    phone.accessibility = false;
    await t.runAsync(app.checkPhone);
    await t.pumpAndSettle();
    expect(find.text('Set up in 3 steps'), findsOneWidget);
    expect(find.text('2 of 3 done'), findsOneWidget);
  });
}
