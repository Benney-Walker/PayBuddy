import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Filters for the History page.
class TxnQuery {
  const TxnQuery({this.from, this.to, this.types, this.statuses, this.search, this.limit});

  /// Inclusive start, exclusive end.
  final DateTime? from;
  final DateTime? to;
  final Set<TxnType>? types;
  final Set<TxnStatus>? statuses;

  /// Matches number, name or transaction ID.
  final String? search;
  final int? limit;
}

/// Local transaction history (sqflite). Nothing leaves the phone unless the
/// agent exports it.
class TxnRepository {
  TxnRepository(this._db);

  final Database _db;

  static const _table = 'transactions';

  /// Holds all that [numbersStartingWith] reads, so it stays fast however
  /// long the history gets.
  static const _numberIndex = 'CREATE INDEX IF NOT EXISTS idx_number ON $_table(number, created_at, customer_name)';

  static Future<TxnRepository> open({String? path, DatabaseFactory? factory, bool singleInstance = true}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'paybuddy.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 3,
        singleInstance: singleInstance,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE $_table (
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
              note TEXT,
              reference TEXT
            )''');
          await db.execute('CREATE INDEX idx_created ON $_table(created_at)');
          await db.execute(_numberIndex);
        },
        // Version 2 (Dec 2026): the agent's reference on agent payments.
        // Version 3 (Dec 2026): an index for the form's number suggestions.
        onUpgrade: (db, from, _) async {
          if (from < 2) await db.execute('ALTER TABLE $_table ADD COLUMN reference TEXT');
          if (from < 3) await db.execute(_numberIndex);
        },
      ),
    );
    return TxnRepository(db);
  }

  Future<TxnRecord> insert(TxnRecord r) async {
    final id = await _db.insert(_table, r.toMap());
    return r.copyWith(id: id);
  }

  Future<void> update(TxnRecord r) => _db.update(_table, r.toMap(), where: 'id = ?', whereArgs: [r.id]);

  Future<TxnRecord?> byId(int id) async {
    final rows = await _db.query(_table, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : TxnRecord.fromMap(rows.first);
  }

  /// Balance and commission checks saved by older versions stay in the
  /// database but are never listed: they are not transactions (Ben, 30 Dec).
  Future<List<TxnRecord>> list([TxnQuery q = const TxnQuery()]) async {
    final checks = [
      for (final t in TxnType.values)
        if (t.isCheck) t.id,
    ];
    final where = <String>['type NOT IN (${List.filled(checks.length, '?').join(',')})'];
    final args = <Object?>[...checks];
    if (q.from != null) {
      where.add('created_at >= ?');
      args.add(q.from!.millisecondsSinceEpoch);
    }
    if (q.to != null) {
      where.add('created_at < ?');
      args.add(q.to!.millisecondsSinceEpoch);
    }
    if (q.types != null && q.types!.isNotEmpty) {
      where.add('type IN (${List.filled(q.types!.length, '?').join(',')})');
      args.addAll(q.types!.map((t) => t.id));
    }
    if (q.statuses != null && q.statuses!.isNotEmpty) {
      where.add('status IN (${List.filled(q.statuses!.length, '?').join(',')})');
      args.addAll(q.statuses!.map((t) => t.id));
    }
    final s = q.search?.trim();
    if (s != null && s.isNotEmpty) {
      final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
      where.add(
        '(customer_name LIKE ? OR txn_id LIKE ? OR reference LIKE ?${digits.isNotEmpty ? ' OR number LIKE ?' : ''})',
      );
      args.addAll(['%$s%', '%$s%', '%$s%', if (digits.isNotEmpty) '%$digits%']);
    }
    final rows = await _db.query(
      _table,
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'created_at DESC',
      limit: q.limit,
    );
    return rows.map(TxnRecord.fromMap).toList();
  }

  /// Every number used before that starts with [digits], most recently used
  /// first, each with the last customer name the network showed for it.
  Future<List<KnownNumber>> numbersStartingWith(String digits) async {
    if (digits.isEmpty) return const [];
    final rows = await _db.rawQuery(
      '''
      SELECT t.number AS number, MAX(t.created_at) AS last,
        (SELECT n.customer_name FROM $_table n
          WHERE n.number = t.number AND n.customer_name IS NOT NULL AND n.customer_name != ''
          ORDER BY n.created_at DESC LIMIT 1) AS name
      FROM $_table t
      WHERE t.number >= ? AND t.number < ?
      GROUP BY t.number
      ORDER BY last DESC''',
      // ':' comes right after '9', so this is every number with that start.
      [digits, '$digits:'],
    );
    return [for (final r in rows) KnownNumber(r['number'] as String, name: r['name'] as String?)];
  }

  Future<void> deleteAll() => _db.delete(_table);

  Future<void> close() => _db.close();
}
