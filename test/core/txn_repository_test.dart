import 'package:flutter_test/flutter_test.dart';
import 'package:pay_buddy/core/models.dart';
import 'package:pay_buddy/core/txn_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('insert, filter, search and update', () async {
    final repo = await TxnRepository.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
    final day = DateTime(2026, 12, 14, 10);
    await repo.insert(
      TxnRecord(
        type: TxnType.cashIn,
        status: TxnStatus.done,
        createdAt: day,
        number: '0241234567',
        customerName: 'Ama Mensah',
        amount: 20000,
        txnId: '7412369852',
      ),
    );
    final out = await repo.insert(
      TxnRecord(
        type: TxnType.cashOut,
        status: TxnStatus.needsCheck,
        createdAt: day.add(const Duration(minutes: 5)),
        number: '0550000042',
        amount: 100000,
      ),
    );
    await repo.insert(
      TxnRecord(
        type: TxnType.cashIn,
        status: TxnStatus.done,
        createdAt: day.subtract(const Duration(days: 1)),
        amount: 5000,
      ),
    );

    expect((await repo.list()).length, 3);
    expect((await repo.list()).first.id, out.id); // newest first
    final today = await repo.list(TxnQuery(from: DateTime(2026, 12, 14), to: DateTime(2026, 12, 15)));
    expect(today.length, 2);
    expect((await repo.list(const TxnQuery(types: {TxnType.cashOut}))).single.amount, 100000);
    expect((await repo.list(const TxnQuery(search: 'ama'))).single.txnId, '7412369852');
    expect((await repo.list(const TxnQuery(search: '024 123'))).length, 1);

    await repo.update(out.copyWith(status: TxnStatus.done));
    expect((await repo.byId(out.id!))!.status, TxnStatus.done);

    await repo.deleteAll();
    expect(await repo.list(), isEmpty);
    await repo.close();
  });
}
