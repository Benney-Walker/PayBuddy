import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/momo_sms.dart';
import 'package:pay_buddy/state/app_state.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final day = DateTime(2026, 12, 18);
  DateTime at(int h, [int m = 0]) => day.add(Duration(hours: h, minutes: m));

  const cashOut =
      'Cash Out made for GHS 500.00 for MICHAEL YEBOAH.Current Balance GHS 5298.03 Available Balance GHS 5298.03.'
      'Financial Transaction ID: 96373983651.Transaction fee is GHS 0.00.';
  const received =
      'Payment received for GHS 10000.00 from HARRY MENSAH ENTERPRISE Current Balance: GHS 15298.03 . '
      'Available Balance: GHS 15298.03. Reference: j. Transaction ID: 96314040710. TRANSACTION FEE: 0.00';
  const cashIn =
      'Cash In made for GHS 10.00 to PAUL APPIAH. Current Balance: GHS 4240.00 Available Balance: GHS 4240.00. '
      'Financial Transaction Id: 96374148709.';

  Future<(FakePhone, AppState)> setup({DateTime? floatAt}) async {
    final phone = readyPhone()..sms = true;
    final app = await makeApp(
      phone,
      prefs: {...readyPrefs, 'float_at': (floatAt ?? at(8)).millisecondsSinceEpoch},
      now: at(18),
    );
    return (phone, app);
  }

  test('a waiting cash-out is marked done by its SMS and the float follows the Current Balance', () async {
    final (phone, app) = await setup();
    await app.repo.insert(
      TxnRecord(
        type: TxnType.cashOut,
        status: TxnStatus.needsCheck,
        createdAt: at(14, 50),
        number: '0241234567',
        customerName: 'MICHAEL YEBOAH',
        amount: 50000,
      ),
    );
    phone.inbox.add(SmsMessage(body: cashOut, at: at(14, 52)));
    await app.syncSms();

    final rows = await app.repo.list();
    expect(rows, hasLength(1));
    expect(rows.single.status, TxnStatus.done);
    expect(rows.single.txnId, '96373983651');
    expect(rows.single.note, AppState.kSmsDoneNote);
    expect(app.float, 529803);
  });

  test('transactions outside the app are added to History, and read only once', () async {
    final (phone, app) = await setup();
    phone.inbox
      ..add(SmsMessage(body: received, at: at(15)))
      ..add(SmsMessage(body: cashIn, at: at(15, 30)));
    await app.syncSms();
    await app.syncSms();

    final rows = await app.repo.list();
    expect(rows, hasLength(2));
    final got = rows.firstWhere((r) => r.type == TxnType.fromAgent);
    expect(got.customerName, 'HARRY MENSAH ENTERPRISE');
    expect(got.amount, 1000000);
    expect(got.note, AppState.kSmsReceivedNote);
    expect(rows.firstWhere((r) => r.type == TxnType.cashIn).note, AppState.kSmsOutsideNote);
    // The newest message's Current Balance wins.
    expect(app.float, 424000);

    // Same transaction ID again (say, the SMS app saved it twice): no new row.
    phone.inbox.add(SmsMessage(body: cashIn, at: at(15, 31)));
    await app.syncSms();
    expect(await app.repo.list(), hasLength(2));
  });

  test("the app's own done cash-in gets the SMS transaction ID instead of a second row", () async {
    final (phone, app) = await setup();
    await app.record(
      TxnRecord(
        type: TxnType.cashIn,
        status: TxnStatus.done,
        createdAt: at(15, 29),
        number: '0241112222',
        amount: 1000,
      ),
    );
    phone.inbox.add(SmsMessage(body: cashIn, at: at(15, 30)));
    await app.syncSms();
    final rows = await app.repo.list();
    expect(rows, hasLength(1));
    expect(rows.single.txnId, '96374148709');
    expect(app.float, 424000);
  });

  test('an SMS older than the last balance check does not move the float', () async {
    final (phone, app) = await setup(floatAt: at(16));
    phone.inbox.add(SmsMessage(body: cashIn, at: at(15, 30)));
    await app.syncSms();
    expect(app.float, 425000);
    expect(await app.repo.list(), hasLength(1));
  });

  test('nothing is read until the agent allows it', () async {
    final (phone, app) = await setup();
    phone.inbox.add(SmsMessage(body: cashIn, at: at(15, 30)));
    phone.sms = false;
    await app.checkPhone();
    await app.syncSms();
    expect(await app.repo.list(), isEmpty);
    expect(app.showSmsPrompt, isTrue);

    expect(await app.requestSmsPermission(), isTrue);
    expect(app.showSmsPrompt, isFalse);
    expect(await app.repo.list(), hasLength(1));
  });
}
