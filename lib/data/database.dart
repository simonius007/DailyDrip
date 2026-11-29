import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'water_data.dart';

/// Lokale SQLite-Datenbank. Alle Daten bleiben auf dem Gerät.
class WaterRepository {
  WaterRepository._(this._db);

  final Database _db;

  static const _version = 1;

  static Future<WaterRepository> open() async {
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, 'triliquid.db'),
      version: _version,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE entries (
            id TEXT PRIMARY KEY,
            ts INTEGER NOT NULL,
            amount_ml INTEGER NOT NULL,
            type TEXT NOT NULL DEFAULT 'water'
          )''');
        await db.execute('CREATE INDEX idx_entries_ts ON entries(ts)');
        await db.execute('''
          CREATE TABLE goals (
            day TEXT PRIMARY KEY,
            goal_ml INTEGER NOT NULL
          )''');
        await db.execute('''
          CREATE TABLE boosts (
            day TEXT NOT NULL,
            kind TEXT NOT NULL,
            extra_ml INTEGER NOT NULL,
            PRIMARY KEY (day, kind)
          )''');
      },
      // Spätere Schema-Änderungen (z. B. neue Getränkefelder) kommen hier hin.
      onUpgrade: (db, oldVersion, newVersion) async {},
    );
    return WaterRepository._(db);
  }

  Future<WaterData> loadAll() async {
    final rows = await _db.query('entries', orderBy: 'ts ASC');
    final goals = await _db.query('goals', orderBy: 'day ASC');
    final boosts = await _db.query('boosts');
    final boostMap = <String, Map<BoostKind, int>>{};
    for (final r in boosts) {
      final kind = BoostKind.values.where((k) => k.name == r['kind']).firstOrNull;
      if (kind == null) continue;
      (boostMap[r['day'] as String] ??= {})[kind] = r['extra_ml'] as int;
    }
    return WaterData(
      entries: rows
          .map(
            (r) => DrinkEntry(
              id: r['id'] as String,
              time: DateTime.fromMillisecondsSinceEpoch(r['ts'] as int),
              amountMl: r['amount_ml'] as int,
              typeId: r['type'] as String,
            ),
          )
          .toList(),
      goalHistory: goals.map((r) => GoalChange(r['day'] as String, r['goal_ml'] as int)).toList(),
      boosts: boostMap,
    );
  }

  Map<String, Object?> _entryRow(DrinkEntry e) => {
    'id': e.id,
    'ts': e.time.millisecondsSinceEpoch,
    'amount_ml': e.amountMl,
    'type': e.typeId,
  };

  Future<void> upsertEntry(DrinkEntry e) =>
      _db.insert('entries', _entryRow(e), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> deleteEntry(String id) => _db.delete('entries', where: 'id = ?', whereArgs: [id]);

  Future<void> setGoal(String day, int goalMl) =>
      _db.insert('goals', {'day': day, 'goal_ml': goalMl}, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> setBoost(String day, BoostKind kind, int? extraMl) async {
    if (extraMl == null || extraMl <= 0) {
      await _db.delete('boosts', where: 'day = ? AND kind = ?', whereArgs: [day, kind.name]);
    } else {
      await _db.insert('boosts', {
        'day': day,
        'kind': kind.name,
        'extra_ml': extraMl,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  /// Übernimmt Daten aus einem Backup. Bei [replace] wird vorher alles gelöscht,
  /// sonst werden nur fehlende Einträge ergänzt (Abgleich über die ID).
  Future<int> importData(WaterData data, {required bool replace}) async {
    var added = 0;
    await _db.transaction((txn) async {
      if (replace) {
        await txn.delete('entries');
        await txn.delete('goals');
        await txn.delete('boosts');
      }
      final batch = txn.batch();
      for (final e in data.entries) {
        batch.insert('entries', _entryRow(e), conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final g in data.goalHistory) {
        batch.insert('goals', {
          'day': g.day,
          'goal_ml': g.goalMl,
        }, conflictAlgorithm: replace ? ConflictAlgorithm.replace : ConflictAlgorithm.ignore);
      }
      data.boosts.forEach((day, kinds) {
        kinds.forEach((kind, ml) {
          batch.insert('boosts', {
            'day': day,
            'kind': kind.name,
            'extra_ml': ml,
          }, conflictAlgorithm: replace ? ConflictAlgorithm.replace : ConflictAlgorithm.ignore);
        });
      });
      final before = Sqflite.firstIntValue(await txn.rawQuery('SELECT COUNT(*) FROM entries')) ?? 0;
      await batch.commit(noResult: true);
      final after = Sqflite.firstIntValue(await txn.rawQuery('SELECT COUNT(*) FROM entries')) ?? 0;
      added = after - before;
    });
    return added;
  }

  Future<void> deleteAll() async {
    await _db.delete('entries');
    await _db.delete('goals');
    await _db.delete('boosts');
  }
}
