# SQLite / sqflite: concept index

**Version:** sqflite 2.4.6, path 1.9.1, sqflite_common_ffi 2.4.7 (tests). Start with [How SQLite thinks](00-how-it-thinks.md).

## Core

| # | Concept | Weight |
|---|---|---|
| 01 | [Opening & versioning](01-opening-versioning.md) | `SqliteService.init`, called from `main`. |
| 02 | [Parameterized queries](02-parameterized-queries.md) | 20 `whereArgs`, 6 `rawQuery`s. |
| 03 | [Transactions & batches](03-transactions-batches.md) | Every workflow step; seeding; CSV import. |
| 04 | [Schema, types, conflicts](04-schema-types-constraints.md) | 7 tables, FKs, CHECK, UNIQUE. |

## Used in passing

- **`COUNT(*)`, `MAX(id)`, `COALESCE`, `||`**: aggregates and string helpers in `sqlite_service.dart:177-191,240-243,441`. [Core functions](https://www.sqlite.org/lang_corefunc.html).
- **`inMemoryDatabasePath` + `databaseFactoryFfiNoIsolate`**: run SQLite in tests on the desktop (`test/widget_test.dart:38-41`).
- **Seed data** in `lib/stub/sample_data.dart`, inserted by `_seed`.

## Boilerplate

- The `campus_care.db` file itself (on device): delete the app or bump `version` to reset it.
