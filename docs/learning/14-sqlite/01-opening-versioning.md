# Opening the database: path, `onCreate`, `onUpgrade`, versions

**Technology:** sqflite 2.4.6, path 1.9.1  
**Category:** core  
**Builds on:** [Futures](../10-dart/01-futures-async-await.md), [Statics & singletons](../10-dart/11-libraries-privacy-statics.md) · **Mental model:** [The database is one file](00-how-it-thinks.md#1-the-database-is-one-file-on-the-device)  
**Official docs:** [sqflite](https://pub.dev/packages/sqflite) · [Persist data with SQLite (Flutter cookbook)](https://docs.flutter.dev/cookbook/persistence/sqlite) · [Migration example](https://github.com/tekartik/sqflite/blob/master/sqflite/doc/migration_example.md)

## In one sentence
`openDatabase(path, version: n, onCreate:, onUpgrade:)` opens (or creates) the file and runs your setup code exactly when the stored schema version differs from `n`.

## Why it exists
On first install there are no tables. After an app update the tables may be out of date. The version number tells sqflite which situation it's in.

## How it works
- `getDatabasesPath()` + `join(...)` from `package:path` builds a correct path on any platform.
- `onConfigure` runs on every open (e.g. enable foreign keys).
- `onCreate(db, version)` runs once when the file is new.
- `onUpgrade(db, old, new)` runs when `version` is higher than the stored one. Real apps apply incremental `ALTER`/`CREATE` steps per version.
- Open once; keep the `Database` object.

## In this codebase
`lib/shared/services/sqlite_service.dart:27-52`
```dart
  static Future<SqliteService> init({String? path}) async {
    await _instance?._db.close();
    _instance = null;
    final db = await openDatabase(
      // `join` from the path package builds a correct path on every platform.
      path ?? join(await getDatabasesPath(), 'campus_care.db'),
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      // Runs once, when the database file is first created.
      onCreate: (db, version) async {
        await _createTables(db);
        await _seed(db);
      },
      // v2: swimlane statuses, completion details, notifications, feedback.
      // ponytail: upgrade drops and reseeds (local dev data only); write real
      // migrations once the app holds data people care about.
      onUpgrade: (db, oldVersion, newVersion) async {
        for (final t in _tables.reversed) {
          await db.execute('DROP TABLE IF EXISTS $t');
        }
        await _createTables(db);
        await _seed(db);
      },
      version: 2,
    );
    return _instance = SqliteService._(db);
  }
```
- `path` override lets tests pass `inMemoryDatabasePath`.
- Closes any previous instance first, so tests can re-init cleanly.
- `onUpgrade` **drops everything** and reseeds: deliberate, documented, dev-only.
- `_tables.reversed` drops child tables (feedback, notifications) before parents, so foreign keys don't block the drops.

## Watch out for
- **Drop-and-reseed upgrade** destroys user data on the next version bump. Fine now (only sample data); must change before real use. See [spot-check](../90-spot-check.md#data-consistency).
- **Hot reload doesn't re-run `onCreate`/`onUpgrade`.** Schema changes need a full restart (or bumping `version`).

## Check yourself
1. **Predict:** A user has the app at `version: 2`. You ship `version: 3` without changing `onUpgrade`. What happens to their data?
2. **Change it:** Remove the `onConfigure` line. Name one thing that silently stops working.
3. **Transfer:** You add a `priority` column to `reports` in v3. Write the safe `onUpgrade` step.

<details><summary>Answers</summary>

1. All tables are dropped and the sample seed is reinserted: their data is gone.
2. Foreign key enforcement: a task could reference a non-existent report and SQLite would accept it.
3. `if (oldVersion < 3) await db.execute("ALTER TABLE reports ADD COLUMN priority TEXT NOT NULL DEFAULT 'medium'");`
</details>
