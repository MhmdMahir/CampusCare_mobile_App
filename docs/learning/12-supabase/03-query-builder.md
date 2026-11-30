# The query builder: select, filters, modifiers, writes

**Technology:** supabase_flutter 2.18.3 (postgrest 2.9.1)  
**Category:** core  
**Builds on:** [Futures](../10-dart/01-futures-async-await.md), [Client & keys](01-client-keys.md) · **Mental model:** [Postgres with an automatic HTTP API](00-how-it-thinks.md#1-its-postgres-with-an-automatic-http-api)  
**Official docs:** [select](https://supabase.com/docs/reference/dart/select) · [Using filters](https://supabase.com/docs/reference/dart/using-filters) · [upsert](https://supabase.com/docs/reference/dart/upsert)

## In one sentence
You chain `.from(table)` → an operation (`select`/`insert`/`update`/`delete`/`upsert`/`count`) → filters (`.eq`, `.or`…) → modifiers (`.order`, `.limit`, `.single`), then `await` it to send one HTTP request.

## Why it exists
It lets you write database queries in Dart, with types, without hand-building URLs. Each chain becomes a PostgREST request, which Postgres runs under the caller's RLS rules.

## How it works
- Nothing is sent until you `await` (the builder is a Future-like object).
- Filters go **after** the operation (`select().eq(...)`, not `eq().select()`).
- `.single()` expects exactly one row (errors otherwise); `.maybeSingle()` allows zero (returns `null`).
- `.count()` returns an `int`.
- `update(...).eq(...).select(...)` returns the updated rows.
- **Default cap: 1,000 rows per request.** Paginate with `.range()`.

## In this codebase
**Building a query conditionally.** `../../../lib/admin/repositories`
```dart
  @override
  Future<List<Report>> getAll({ReportStatus? status, int? limit}) async {
    var q = _db.from('reports').select();
    if (status != null) q = q.eq('status', status.name);
    final ordered = q.order('submitted_at', ascending: false);
    final rows = await (limit == null ? ordered : ordered.limit(limit));
    return [for (final r in rows) Report.fromMap(r)];
  }
```
`var q` is reassigned because each call returns a new builder. The filter is added only if needed; the request goes out at `await`.

**Update + read back in one round trip.** `:250-258`
```dart
  Future<void> approveCompletion(String taskId) async {
    final task = await _db
        .from('tasks')
        .update({'status': TaskStatus.completed.name})
        .eq('id', taskId)
        .select('report_id')
        .single();
    final reportId = task['report_id'] as String;
```

**Guarded update.** `:212-218`: `.eq('id', taskId).eq('status', TaskStatus.open.name)` only self-assigns if the task is *still* open, so two staff can't both grab it.

**Upsert.** `:133-137`: `.upsert(..., onConflict: 'report_id')` inserts feedback or replaces the existing one for that report.

**`or` filter string.** `:406-414`
```dart
    final rows = await _db
        .from('notifications')
        .select()
        .or(
          'recipient_email.eq."${user.email}",'
          'and(recipient_email.is.null,recipient_role.eq.${user.role.name})',
        )
        .order('created_at', ascending: false);
```
PostgREST's filter mini-language: "sent to my email, OR (sent to no one specific AND to my role)".

Also used in: `.eq(` 23 times; `maybeSingle` 4 times; all in this one file.

## Watch out for
- **The 1,000-row cap is silent.** `getAll()` with no limit returns at most 1,000 reports. See [spot-check](../90-spot-check.md#performance).
- **String-built filters.** The email is interpolated into the `.or` string. Quotes help, but an email containing `"` would break it. Recognise it: `${...}` inside `.or(...)` / `.filter(...)`.
- **Several awaits = several requests = no transaction.** See [spot-check](../90-spot-check.md#data-consistency).
- **`count()` + `head`.** The TypeScript version uses `select('*', { count: 'exact', head: true })` to count without fetching rows (`supabase/functions/chat/tools.ts:82`).

## Check yourself
1. **Predict:** `getById('R-9999')` where no such report exists. What happens?
2. **Change it:** In `selfAssign`, drop `.eq('status', TaskStatus.open.name)`. Two staff tap "Assign me" at the same moment. Result?
3. **Transfer:** Fetch page 3 of reports, 20 per page, newest first.

<details><summary>Answers</summary>

1. `.single()` throws a `PostgrestException` (no rows), which `DbBuilder` shows as "Could not load data".
2. Both updates succeed; the second overwrites the first's `assignee`. The first person thinks they own it.
3. `_db.from('reports').select().order('submitted_at', ascending: false).range(40, 59)`.
</details>
