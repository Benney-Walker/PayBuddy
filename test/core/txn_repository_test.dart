import 'dart:io';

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
        type: TxnType.toAgent,
        status: TxnStatus.done,
        createdAt: day.add(const Duration(minutes: 9)),
        number: '0598765432',
        amount: 50000,
        reference: 'Kofi shop DEC',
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

    expect((await repo.list()).length, 4);
    expect((await repo.list())[1].id, out.id); // newest first
    final today = await repo.list(TxnQuery(from: DateTime(2026, 12, 14), to: DateTime(2026, 12, 15)));
    expect(today.length, 3);
    expect((await repo.list(const TxnQuery(types: {TxnType.cashOut}))).single.amount, 100000);
    expect((await repo.list(const TxnQuery(search: 'ama'))).single.txnId, '7412369852');
    expect((await repo.list(const TxnQuery(search: '024 123'))).length, 1);
    final byRef = (await repo.list(const TxnQuery(search: 'kofi'))).single;
    expect(byRef.reference, 'Kofi shop DEC');
    expect(byRef.number, '0598765432');

    await repo.update(out.copyWith(status: TxnStatus.done));
    expect((await repo.byId(out.id!))!.status, TxnStatus.done);

    await repo.deleteAll();
    expect(await repo.list(), isEmpty);
    await repo.close();
  });

  test('checks saved by older versions are kept but never listed', () async {
    final repo = await TxnRepository.open(
      path: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
      singleInstance: false,
    );
    final at = DateTime(2026, 12, 29, 10);
    TxnRecord rec(TxnType type) => TxnRecord(type: type, status: TxnStatus.done, createdAt: at, amount: 8308);
    final balance = await repo.insert(rec(TxnType.balance));
    final commission = await repo.insert(rec(TxnType.commission));
    final cashIn = await repo.insert(rec(TxnType.cashIn));

    expect((await repo.list()).single.id, cashIn.id);
    expect((await repo.list(const TxnQuery(limit: 1))).single.id, cashIn.id);
    expect(await repo.list(const TxnQuery(types: {TxnType.balance})), isEmpty);
    expect(await repo.byId(balance.id!), isNotNull);
    expect(await repo.byId(commission.id!), isNotNull);
    await repo.close();
  });

  test('an older database gains the reference column and keeps its records', () async {
    final path = '${Directory.systemTemp.createTempSync('pb').path}/old.db';
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute('''
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT NOT NULL,
            status TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            number TEXT NOT NULL DEFAULT '',
            customer_name TEXT,
            amount INTEGER,
            txn_id TEXT,
            balance_after INTEGER,
            sim_label TEXT NOT NULL DEFAULT '',
            raw_message TEXT NOT NULL DEFAULT '',
            note TEXT
          )'''),
      ),
    );
    await old.insert('transactions', {'type': 'to_agent', 'status': 'done', 'created_at': 1, 'amount': 100});
    await old.close();

    final repo = await TxnRepository.open(path: path, factory: databaseFactoryFfi, singleInstance: false);
    expect((await repo.list()).single.reference, isNull);
    await repo.insert(
      TxnRecord(type: TxnType.toAgent, status: TxnStatus.done, createdAt: DateTime(2026, 12, 22), reference: 'INV 9'),
    );
    expect((await repo.list(const TxnQuery(search: 'INV 9'))).single.reference, 'INV 9');
    await repo.close();
  });
}
