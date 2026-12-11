# Joins by embedding related tables

**Technology:** supabase_flutter 2.18.3 · supabase-js 2 (edge function)  
**Category:** core  
**Builds on:** [Query builder](03-query-builder.md) · **Mental model:** [Postgres with an automatic HTTP API](00-how-it-thinks.md#1-its-postgres-with-an-automatic-http-api)  
**Official docs:** [Querying joins and nested tables](https://supabase.com/docs/guides/database/joins-and-nesting)

## In one sentence
Writing `select('*, reports(title, venue, room)')` asks Supabase to follow the foreign key from `tasks` to `reports` and nest the matching report inside each task row.

## Why it exists
A task list needs each task's report title and location. Without embedding you'd fetch tasks, then one request per report (the "N+1" problem). PostgREST reads the foreign keys and does a real SQL join for you.

## How it works
- It works only if a **foreign key** exists (`tasks.report_id → reports.id`).
- The nested value is a map (many-to-one) or a list (one-to-many).
- Default behaviour is like a LEFT JOIN: a task with no report still comes back, with `reports: null`. Add `!inner` to drop those.
- `alias:relation(...)` renames; `relation!fk_name(...)` picks one of several FKs.

## In this codebase
`../../../lib/admin/repositories`, trimmed:
```dart
  static Task _fromRow(Map<String, dynamic> row) {
    final report = row['reports'] as Map<String, dynamic>?;
    final room = report?['room'] as String?;
    return Task.fromMap({
      ...row,
      'report_title': report?['title'],
      'location': report == null
          ? null
          : '${report['venue']}${room == null ? '' : ' · $room'}',
    });
  }

  @override
  Future<List<Task>> getAll({TaskStatus? status, int? limit}) async {
    var q = _db.from('tasks').select('*, reports(title, venue, room)');
    // ...
```
- `row['reports']` is the embedded report (or null).
- `_fromRow` flattens it into the `report_title` / `location` keys that `Task.fromMap` already understands, because the SQLite version produces exactly those names with a SQL `JOIN` (`lib/shared/services/sqlite_service.dart:240-243`). Same model, two backends.

Same idea in TypeScript, `supabase/functions/chat/tools.ts:7`:
```ts
const TASK_COLS = 'id, title, report_id, assignee, due_date, priority, status, instructions, reject_reason, reports(title, venue, room)';
```

## Watch out for
- **No FK, no embed.** If the hosted `tasks.report_id` has no foreign key, the request errors ("could not find a relationship"). The table DDL isn't in this repo, so you can't check it from code.
- **RLS applies to the embedded table too.** If a user can read a task but not its report, `reports` comes back null.

## Check yourself
1. **Predict:** A task's report row was deleted (and no FK cascade). What does `_fromRow` produce for `location`?
2. **Change it:** Change the select to `'*, reports!inner(title, venue, room)'`. What changes in the list?
3. **Transfer:** Fetch venues with all reports filed at each. What's the select string, and what type is the nested value?

<details><summary>Answers</summary>

1. `null` (the embed is null), so the UI shows the task with no location.
2. Tasks with no matching (or unreadable) report disappear from results.
3. Only possible with an FK from `reports` to `venues` (today `reports.venue` is a name string, not an FK). With one: `select('*, reports(*)')`; the nested value is a list.
</details>
