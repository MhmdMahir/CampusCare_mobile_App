# Queries with `?` placeholders (and why not string interpolation)

**Technology:** sqflite 2.4.6  
**Category:** core  
**Builds on:** [Opening the database](01-opening-versioning.md), [Collection literals](../10-dart/06-collection-literals.md) · **Mental model:** [sqflite passes SQL through](00-how-it-thinks.md#3-sqflite-passes-sql-through-it-doesnt-understand-it)  
**Official docs:** [sqflite SQL guide](https://github.com/tekartik/sqflite/blob/master/sqflite/doc/sql.md) · [SELECT](https://www.sqlite.org/lang_select.html) · [Core functions](https://www.sqlite.org/lang_corefunc.html)

## In one sentence
Write `where: 'id = ?', whereArgs: [id]` so SQLite receives the value separately from the SQL text, which makes quotes harmless and SQL injection impossible.

## Why it exists
If you build `"... WHERE name = '$name'"` and the name is `O'Brien`, the SQL breaks. If it's `x' OR '1'='1`, the query means something else entirely. Placeholders keep data as data.

## How it works
- Helper methods: `query(table, where:, whereArgs:, orderBy:, limit:)`, `insert`, `update`, `delete`.
- `rawQuery(sql, args)` for joins and aggregates; still use `?` in `sql`.
- Each `?` is filled, in order, from the args list.
- Results come back as `List<Map<String, Object?>>`, one map per row.
- Only **values** can be placeholders. Table and column names can't, so those must come from your own code, never user input.

## In this codebase
`lib/shared/services/sqlite_service.dart:166-175`
```dart
  Future<List<Report>> reports({ReportStatus? status, int? limit}) async {
    final rows = await _db.query(
      'reports',
      where: status == null ? null : 'status = ?',
      whereArgs: status == null ? null : [status.name],
      orderBy: 'submitted_at DESC',
      limit: limit,
    );
    return [for (final row in rows) Report.fromMap(row)];
  }
```

A join written by hand, `:240-252`:
```dart
  static const _taskSelect = '''
    SELECT tasks.*, reports.title AS report_title,
      reports.venue || COALESCE(' · ' || reports.room, '') AS location
    FROM tasks JOIN reports ON reports.id = tasks.report_id''';

  Future<List<Task>> tasks({TaskStatus? status, int? limit}) async {
    final rows = await _db.rawQuery(
      '$_taskSelect${status == null ? '' : ' WHERE tasks.status = ?'} '
      'ORDER BY tasks.id DESC${limit == null ? '' : ' LIMIT $limit'}',
      [?status?.name],
    );
```
- The status value goes through `?`. `LIMIT $limit` is interpolated, which is safe only because `limit` is a Dart `int`, never user text.
- Two adjacent string literals are joined by Dart into one string.
- `||` is SQLite string concatenation. `COALESCE(' · ' || room, '')`: if `room` is NULL the concatenation is NULL, so COALESCE gives `''`. That builds "Block D · D201" or just "Block D", matching `Report.location`.

The code even says why, at `:564-566`:
```dart
      // Pass the id as a whereArg to prevent SQL injection.
      where: 'id = ?',
      whereArgs: [c.id],
```

Also used in: `whereArgs` 20 times, all in `sqlite_service.dart`.

## Watch out for
- **Interpolated table names.** `_nextId` does `'SELECT MAX(id) AS id FROM $table'` (`:441`). Safe because `table` is always a literal from this file. Recognise it: `$` inside SQL; ask "can a user ever control this?"
- **`MAX(id)` on text IDs** compares as text: `'R-10000'` < `'R-9999'`. See [spot-check](../90-spot-check.md#data-consistency).

## Check yourself
1. **Predict:** `countReportsBy("O'Brien")`. Does the query break?
2. **Change it:** Rewrite `where: 'name = ?', whereArgs: [name]` as `where: "name = '$name'"`. What input deletes the wrong rows in a `delete` call?
3. **Transfer:** Search reports by a user-typed keyword in the title. Write the `query` call.

<details><summary>Answers</summary>

1. No. The name is passed as an argument, so the apostrophe is just data.
2. `x' OR '1'='1` turns the WHERE into "always true": every row matches.
3. `_db.query('reports', where: 'title LIKE ?', whereArgs: ['%$keyword%'])`. Interpolating *into the argument* is fine; it's still a value.
</details>
