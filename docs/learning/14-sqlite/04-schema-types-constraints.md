# Schema: types, constraints, foreign keys, conflict handling

**Technology:** SQLite via sqflite 2.4.6  
**Category:** core  
**Builds on:** [Opening the database](01-opening-versioning.md) · **Mental model:** [Types are suggestions](00-how-it-thinks.md#2-types-are-suggestions-you-bring-the-structure)  
**Official docs:** [Datatypes in SQLite](https://www.sqlite.org/datatype3.html) · [Foreign keys](https://www.sqlite.org/foreignkeys.html) · [ON CONFLICT](https://www.sqlite.org/lang_conflict.html)

## In one sentence
`CREATE TABLE` declares columns with type affinities and constraints (`PRIMARY KEY`, `NOT NULL`, `UNIQUE`, `CHECK`, `REFERENCES`); a conflict algorithm decides what happens when an insert breaks one.

## Why it exists
Constraints make bad data impossible at the lowest level, whatever the app code does. They're also the safety net under bugs.

## How it works
- Five storage classes: NULL, INTEGER, REAL, TEXT, BLOB. Declared types are only preferences unless the table is `STRICT`.
- Dates: store ISO-8601 text (sorts correctly as text). Booleans: 0/1.
- `INTEGER PRIMARY KEY AUTOINCREMENT`: SQLite assigns ids; passing `id: null` lets it.
- `REFERENCES other(id)` only enforced after `PRAGMA foreign_keys = ON`.
- Conflict algorithms: `ABORT` (default), `IGNORE` (skip the row), `REPLACE` (**delete** the existing row, insert the new one), `FAIL`, `ROLLBACK`.

## In this codebase
`lib/shared/services/sqlite_service.dart:121-141`
```dart
    await db.execute('''
      CREATE TABLE notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        recipient_email TEXT,
        recipient_role TEXT,
        message TEXT NOT NULL,
        report_id TEXT REFERENCES reports(id),
        task_id TEXT REFERENCES tasks(id),
        created_at TEXT NOT NULL,
        read INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE feedback (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        report_id TEXT NOT NULL UNIQUE REFERENCES reports(id),
        user_email TEXT NOT NULL,
        rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
        comment TEXT,
        submitted_at TEXT NOT NULL
      )''');
```
- `created_at TEXT`: dates as ISO strings (from `toIso8601String()`).
- `read INTEGER ... DEFAULT 0`: boolean as 0/1.
- `report_id ... UNIQUE`: at most one feedback per report.
- `CHECK (rating BETWEEN 1 AND 5)`: the database rejects a 6-star rating even if the UI has a bug.

**Conflict handling.** `:421-427`
```dart
  Future<void> insertFeedback(ReportFeedback f) async {
    await _db.insert(
      'feedback',
      f.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
```
A second feedback for the same report hits `UNIQUE(report_id)`; `replace` deletes the old one and inserts the new: "edit my feedback" for free. The Supabase side does the same with `upsert(onConflict: 'report_id')`.

Also used in: `ConflictAlgorithm.ignore` for bulk user import (`:537`); `ConflictAlgorithm.replace` for categories/venues (`:556`, `:586`).

## Watch out for
- **`REPLACE` deletes, then inserts.** The row gets a new `id`, and with foreign keys on, rows pointing at the old one can block it or be affected. Recognise it: `replace` on a table other tables reference. Here `categories`/`venues` use `replace` on *insert* with `id: null`, so it only matters on a name clash (`UNIQUE name`).
- **Text IDs like `R-0142`** sort as text; see [spot-check](../90-spot-check.md#data-consistency).
- **The hosted Postgres schema may differ.** These constraints are the SQLite copy; the Supabase table definitions aren't in the repo.

## Check yourself
1. **Predict:** Insert feedback with `rating: 0`. What happens?
2. **Change it:** Remove `UNIQUE` from `feedback.report_id`. What does `insertFeedback` now do on a second submission?
3. **Transfer:** Add a `due_soon` boolean to tasks. Column definition?

<details><summary>Answers</summary>

1. The `CHECK` fails and the insert throws a `DatabaseException`.
2. Inserts a second row (no conflict to replace), and `feedbackFor` returns whichever `rows.first` happens to be.
3. `due_soon INTEGER NOT NULL DEFAULT 0 CHECK (due_soon IN (0, 1))`, mapped with `? 1 : 0` / `== 1` in Dart.
</details>
