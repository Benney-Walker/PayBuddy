import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final at = DateTime(2026, 12, 18, 10);

  TxnRecord txn(TxnType type, TxnStatus status, int amount, {String number = '0241234567'}) =>
      TxnRecord(type: type, status: status, createdAt: at, number: number, amount: amount);

  test('successful cash-in and airtime take from the float, cash-out adds to it', () async {
    final app = await makeApp(readyPhone(), prefs: readyPrefs); // float GH₵ 4,250.00
    final a = await app.record(txn(TxnType.cashIn, TxnStatus.done, 20000));
    expect(app.float, 405000);
    expect(a.balanceAfter, 405000);
    await app.record(txn(TxnType.airtime, TxnStatus.done, 500));
    expect(app.float, 404500);
    await app.record(txn(TxnType.cashOut, TxnStatus.done, 10000));
    expect(app.float, 414500);
    await app.record(txn(TxnType.toAgent, TxnStatus.done, 4500));
    expect(app.float, 410000);
  });

  test('a payment above the balance that went through: the balance was wrong, so it is unknown again', () async {
    final app = await makeApp(readyPhone(), prefs: readyPrefs); // float GH₵ 4,250.00
    final a = await app.record(txn(TxnType.cashIn, TxnStatus.done, 500000));
    expect(a.balanceAfter, isNull);
    expect(app.float, isNull); // never a negative balance

    final other = await makeApp(readyPhone(), prefs: readyPrefs);
    final open = await other.record(txn(TxnType.dataBundle, TxnStatus.needsCheck, 500000));
    expect(other.float, 425000);
    await other.settle(open, wentThrough: true);
    expect(other.float, isNull);

    final failed = await makeApp(readyPhone(), prefs: readyPrefs);
    await failed.record(txn(TxnType.cashIn, TxnStatus.failed, 500000));
    expect(failed.float, 425000);
  });

  test('failed and not-yet-confirmed ones leave the float alone', () async {
    final app = await makeApp(readyPhone(), prefs: readyPrefs);
    await app.record(txn(TxnType.cashIn, TxnStatus.failed, 20000));
    final open = await app.record(txn(TxnType.cashOut, TxnStatus.needsCheck, 10000));
    expect(app.float, 425000);
    expect(open.balanceAfter, isNull);
  });

  test('a waiting cash-out moves the float only once the agent says it went through', () async {
    final app = await makeApp(readyPhone(), prefs: readyPrefs);
    final open = await app.record(txn(TxnType.cashOut, TxnStatus.needsCheck, 10000));
    final done = await app.settle(open, wentThrough: true);
    expect(app.float, 435000);
    expect(done.balanceAfter, 435000);
    // Settling again does not add it twice.
    await app.settle(done, wentThrough: true);
    expect(app.float, 435000);

    final other = await app.record(txn(TxnType.cashIn, TxnStatus.needsCheck, 5000));
    await app.settle(other, wentThrough: false);
    expect(app.float, 435000);
  });

  test('a balance read from the network wins; no float yet means nothing to update', () async {
    final app = await makeApp(readyPhone(), prefs: readyPrefs);
    await app.record(
      TxnRecord(type: TxnType.balance, status: TxnStatus.done, createdAt: at, amount: 477603, balanceAfter: 477603),
    );
    expect(app.float, 477603);

    final fresh = await makeApp(readyPhone(), prefs: {...readyPrefs}..remove('float'));
    await fresh.record(txn(TxnType.cashIn, TxnStatus.done, 20000));
    expect(fresh.float, isNull);
  });

  test('numbers used before are found from the first digits, newest first, with a name', () async {
    final app = await makeApp(readyPhone(), prefs: readyPrefs);
    await app.repo.insert(
      TxnRecord(
        type: TxnType.cashIn,
        status: TxnStatus.done,
        createdAt: at,
        number: '0241234567',
        customerName: 'AMA MENSAH',
      ),
    );
    await app.repo.insert(
      TxnRecord(
        type: TxnType.airtime,
        status: TxnStatus.done,
        createdAt: at.add(const Duration(hours: 1)),
        number: '0241234567',
      ),
    );
    await app.repo.insert(
      TxnRecord(
        type: TxnType.cashOut,
        status: TxnStatus.done,
        createdAt: at.add(const Duration(hours: 2)),
        number: '0241299999',
      ),
    );
    await app.repo.insert(TxnRecord(type: TxnType.cashIn, status: TxnStatus.done, createdAt: at, number: '0551234567'));
    final found = await app.knownNumbers('02412');
    expect(found.map((k) => k.number), ['0241299999', '0241234567']);
    expect(found.last.name, 'AMA MENSAH');
    expect(found.first.name, isNull);
    expect(await app.knownNumbers('02419'), isEmpty);
  });
}
