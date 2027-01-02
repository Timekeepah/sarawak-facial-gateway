import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local SQLite cache (`sfg_receipts.db`) matching `CONTRACT.md` section 5.
///
/// Every receipt query is scoped by `user_id` so another user's cached rows
/// are never returned.
class SfgLocalDb {
  SfgLocalDb({this._databaseFactory, this._databasePath});

  static const String dbName = 'sfg_receipts.db';
  static const int dbVersion = 5;
  static const Object _writeGuardZoneKey = Object();

  /// Runs [action] with a transactional write guard inspected by
  /// [upsertAlertForUser] without changing its public signature.
  static Future<T> runWithWriteGuard<T>(
    bool Function() shouldWrite,
    Future<T> Function() action,
  ) {
    return runZoned(action, zoneValues: {_writeGuardZoneKey: shouldWrite});
  }

  final DatabaseFactory? _databaseFactory;
  final String? _databasePath;
  Database? _database;
  final Map<String, int> _userWriteEpochs = <String, int>{};

  int writeEpochForUser(String userId) => _userWriteEpochs[userId] ?? 0;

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
        singleInstance: _databasePath != inMemoryDatabasePath,
        onCreate: (db, _) async {
          await _createV1Tables(db);
          await _createV2Tables(db);
        },
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 2) {
            await _createV2Tables(db);
          }
          if (oldVersion < 3) {
            await db.execute(
              'ALTER TABLE receipts ADD COLUMN auth_method TEXT',
            );
          }
          if (oldVersion < 4) {
            await db.execute(
              'UPDATE receipts SET merchant_location = NULL, '
              'latitude = NULL, longitude = NULL',
            );
          }
          if (oldVersion < 5) {
            await db.execute(
              "UPDATE cached_profiles SET email = '', ic_number = ''",
            );
          }
        },
      ),
    );
    _database = opened;
    return opened;
  }

  Future<void> _createV1Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS receipts (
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
        auth_method TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_receipts_user_created '
      'ON receipts(user_id, created_at DESC)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS kiosks_cache (
        id TEXT PRIMARY KEY,
        kiosk_name TEXT NOT NULL,
        merchant_name TEXT NOT NULL,
        merchant_location TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        is_active INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cached_profiles (
        user_id TEXT PRIMARY KEY,
        display_name TEXT NOT NULL,
        email TEXT NOT NULL,
        ic_number TEXT NOT NULL,
        ic_number_masked TEXT NOT NULL,
        profile_state TEXT NOT NULL,
        enrolment_status TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS alerts (
        id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        created_at TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (user_id, id)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_alerts_user_created '
      'ON alerts(user_id, created_at DESC)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_prefs (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> replaceReceiptsForUser(
    String userId,
    List<Map<String, Object?>> rows, {
    bool Function()? shouldWrite,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      if (shouldWrite != null && !shouldWrite()) {
        return;
      }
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

  Future<void> upsertCachedProfile(Map<String, Object?> row) async {
    final db = await database;
    await db.insert(
      'cached_profiles',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, Object?>?> getCachedProfile(String userId) async {
    final db = await database;
    final rows = await db.query(
      'cached_profiles',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return Map<String, Object?>.from(rows.first);
  }

  Future<void> deleteCachedProfile(String userId) async {
    final db = await database;
    await db.delete(
      'cached_profiles',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  /// Removes all locally cached personal rows for [userId] on sign-out.
  Future<void> deleteAllDataForUser(String userId) async {
    _userWriteEpochs[userId] = (_userWriteEpochs[userId] ?? 0) + 1;
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'cached_profiles',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      await txn.delete('receipts', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('alerts', where: 'user_id = ?', whereArgs: [userId]);
    });
  }

  Future<void> upsertAlertForUser(
    String userId,
    Map<String, Object?> row,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      final shouldWrite = Zone.current[_writeGuardZoneKey] as bool Function()?;
      if (shouldWrite != null && !shouldWrite()) {
        return;
      }
      final existing = await txn.query(
        'alerts',
        columns: ['is_read'],
        where: 'user_id = ? AND id = ?',
        whereArgs: [userId, row['id']],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        return;
      }
      await txn.insert('alerts', {
        ...row,
        'user_id': userId,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
  }

  Future<List<Map<String, Object?>>> getAlertsForUser(String userId) async {
    final db = await database;
    final rows = await db.query(
      'alerts',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(Map<String, Object?>.from).toList(growable: false);
  }

  Future<void> markAlertReadForUser(String userId, String alertId) async {
    final db = await database;
    await db.update(
      'alerts',
      {'is_read': 1},
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, alertId],
    );
  }

  Future<String?> getPref(String key) async {
    final db = await database;
    final rows = await db.query(
      'app_prefs',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return rows.first['value'] as String?;
  }

  Future<void> setPref(String key, String value) async {
    final db = await database;
    await db.insert('app_prefs', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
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
