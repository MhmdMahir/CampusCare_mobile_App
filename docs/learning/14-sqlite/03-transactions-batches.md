# Transactions and batches

**Technology:** sqflite 2.4.6  
**Category:** core  
**Builds on:** [Parameterized queries](02-parameterized-queries.md), [Futures](../10-dart/01-futures-async-await.md) · **Mental model:** [Transactions make several writes one](00-how-it-thinks.md#4-transactions-make-several-writes-one)  
**Official docs:** [SQLite transactions](https://www.sqlite.org/lang_transaction.html) · [sqflite](https://pub.dev/packages/sqflite)

## In one sentence
`db.transaction((txn) async {...})` makes a group of writes all-or-nothing; `db.batch()` queues many statements and sends them in one go.

## Why it exists
Approving a report touches three tables: insert a task, update the report, insert notifications. If the app crashes halfway, you'd have a task for a report that still says "pending". A transaction prevents that half-state. Batches exist for speed: seeding 30 rows in one call instead of 30.

## How it works
- Inside the callback, use **`txn`** for every statement. Using `db` inside a transaction deadlocks.
- If the callback throws, everything is rolled back; if it returns, it commits.
- `batch.insert(...)` etc. only queue; `await batch.commit()` runs them. `noResult: true` skips collecting results.
- A batch's `commit()` returns one result per statement (e.g. inserted row ids).

## In this codebase
`lib/shared/services/sqlite_service.dart:268-294`, trimmed:
```dart
  Future<void> approveReportWithTask(Task task) async {
    final status = task.assignee == null
        ? TaskStatus.open
        : TaskStatus.inProgress;
    await _db.transaction((txn) async {
      await txn.insert('tasks', {...task.toMap(), 'status': status.name});
      await _setReportStatus(txn, task.reportId, ReportStatus.inProgress);
      await _notify(
        txn,
        AppNotification(
          // ...
        ),
      );
      await _notifyReporter(
        txn,
        // ...
      );
    });
  }
```
The helpers take a `Transaction txn` parameter (`:447-506`), so it's impossible for them to accidentally use `_db`.

Compare the **Supabase** version of the same operation (`../../../lib/admin/repositories`): four separate `await`s, four HTTP requests, no transaction. Same interface, different guarantees. See [spot-check](../90-spot-check.md#data-consistency).

**Batch for bulk insert.** `:531-542`
```dart
  Future<int> insertUsers(List<AppUser> users) async {
    final batch = _db.batch();
    for (final u in users) {
      batch.insert(
        'users',
        u.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    final ids = await batch.commit();
    return ids.where((id) => id != null && id != 0).length;
  }
```
With `ignore`, a duplicate email inserts nothing and returns 0, so counting non-zero ids gives "how many were created".

Also used in: `transaction` in 5 workflow methods; `batch` in `_seed` (`:144-162`).

## Watch out for
- **`_db` inside a transaction callback.** Recognise it: any `_db.` between `transaction((txn) async {` and its closing `});`.
- **Non-DB work inside a transaction** (network calls) holds the lock for a long time.

## Check yourself
1. **Predict:** In `approveReportWithTask`, `_notifyReporter` throws. Does the task exist afterwards?
2. **Change it:** Replace `txn.insert` with `_db.insert` on the first line. What happens?
3. **Transfer:** You import 5,000 products. Transaction, batch, or both?

<details><summary>Answers</summary>

1. No. The exception rolls back the insert and the report update.
2. It waits for the transaction's lock while the transaction waits for it: a deadlock (the app hangs on that call).
3. Both: a batch for speed, committed inside a transaction (or `batch.commit()` which is itself atomic by default) so a failure leaves no partial import.
</details>
