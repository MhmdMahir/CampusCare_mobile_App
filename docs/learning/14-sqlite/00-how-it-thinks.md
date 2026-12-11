# How SQLite (and sqflite) thinks

**Version:** sqflite 2.4.6 (latest on pub.dev at time of writing) · path 1.9.1 · tests use sqflite_common_ffi 2.4.7

## 1. The database is one file on the device

No server, no network, no users or roles. The whole database is `campus_care.db` in the app's data folder. Opening it is cheap and you keep it open for the app's lifetime ([sqflite](https://pub.dev/packages/sqflite)).

Where it shows up: `SqliteService.init` opens once and stores a singleton (`lib/shared/services/sqlite_service.dart:27-52`). → [01 Opening & versioning](01-opening-versioning.md)

## 2. Types are suggestions; you bring the structure

Each value has one of five storage classes: NULL, INTEGER, REAL, TEXT, BLOB. A column's declared type is only a preference. There's no boolean or date type ([Datatypes](https://www.sqlite.org/datatype3.html)). Dates are stored as ISO text, booleans as 0/1. Foreign keys are **off** unless you turn them on per connection ([Foreign keys](https://www.sqlite.org/foreignkeys.html)).

Where it shows up: `'read': read ? 1 : 0, // SQLite has no bool type` (`lib/shared/models/app_notification.dart:49`); `PRAGMA foreign_keys = ON` (`sqlite_service.dart:33`). → [04 Schema, types, conflicts](04-schema-types-constraints.md)

## 3. sqflite passes SQL through; it doesn't understand it

sqflite doesn't parse your SQL; it hands it to SQLite. So *you* are responsible for safe SQL: values go in `?` placeholders, never in string interpolation ([sqflite SQL guide](https://github.com/tekartik/sqflite/blob/master/sqflite/doc/sql.md)).

Where it shows up: `whereArgs` 20 times in `sqlite_service.dart`. → [02 Parameterized queries](02-parameterized-queries.md)

## 4. Transactions make several writes one

Outside a transaction every statement commits on its own. Inside `db.transaction((txn) async {...})`, all statements commit together or none do ([Transactions](https://www.sqlite.org/lang_transaction.html)). Inside, use `txn`, never `db`, or you deadlock.

Where it shows up: every workflow step (submit, reject, approve) in `sqlite_service.dart:203-393`. → [03 Transactions & batches](03-transactions-batches.md)
