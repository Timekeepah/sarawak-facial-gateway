import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local SQLite cache (`sfg_receipts.db`) matching `CONTRACT.md` section 5.
///
/// Every receipt query is scoped by `user_id` so another user's cached rows
/// are never returned.
class SfgLocalDb {
  SfgLocalDb({this._databaseFactory, this._databasePath});

  static const String dbName = 'sfg_receipts.db';
  static const int dbVersion = 1;

  final DatabaseFactory? _databaseFactory;
  final String? _databasePath;
  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }

    final factory = _databaseFactory ?? databaseFactory;
    final path =
        _databasePath ?? p.join(await factory.getDatabasesPath(), dbName);

    final opened = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: dbVersion,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE receipts (
              id TEXT PRIMARY KEY,
              user_id TEXT NOT NULL,
              reference TEXT NOT NULL,
              type TEXT NOT NULL,
              status TEXT NOT NULL,
              amount REAL NOT NULL,
              balance_after REAL NOT NULL,
              merchant_name TEXT,
              kiosk_id TEXT,
              merchant_location TEXT,
              latitude REAL,
              longitude REAL,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute(
            'CREATE INDEX idx_receipts_user_created '
            'ON receipts(user_id, created_at DESC)',
          );
          await db.execute('''
            CREATE TABLE kiosks_cache (
              id TEXT PRIMARY KEY,
              kiosk_name TEXT NOT NULL,
              merchant_name TEXT NOT NULL,
              merchant_location TEXT NOT NULL,
              latitude REAL NOT NULL,
              longitude REAL NOT NULL,
              is_active INTEGER NOT NULL
            )
          ''');
        },
      ),
    );
    _database = opened;
    return opened;
  }

  Future<void> replaceReceiptsForUser(
    String userId,
    List<Map<String, Object?>> rows,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('receipts', where: 'user_id = ?', whereArgs: [userId]);
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert('receipts', {
          ...row,
          'user_id': userId,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<Map<String, Object?>>> getReceiptsForUser(String userId) async {
    final db = await database;
    final rows = await db.query(
      'receipts',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(Map<String, Object?>.from).toList(growable: false);
  }

  Future<Map<String, Object?>?> getReceiptByIdForUser(
    String userId,
    String receiptId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'receipts',
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, receiptId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return Map<String, Object?>.from(rows.first);
  }

  Future<void> replaceKiosks(List<Map<String, Object?>> rows) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('kiosks_cache');
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(
          'kiosks_cache',
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<Map<String, Object?>>> getCachedKiosks() async {
    final db = await database;
    final rows = await db.query('kiosks_cache');
    return rows.map(Map<String, Object?>.from).toList(growable: false);
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    await db?.close();
  }
}
