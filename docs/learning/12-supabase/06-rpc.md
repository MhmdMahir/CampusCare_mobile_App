# RPC: calling a Postgres function from Dart

**Technology:** supabase_flutter 2.18.3  
**Category:** core  
**Builds on:** [Query builder](03-query-builder.md), [Generics & casts](../10-dart/09-generics.md) · **Mental model:** [Logic goes into Postgres functions](00-how-it-thinks.md#4-logic-that-cant-be-a-query-goes-into-postgres-functions-or-edge-functions)  
**Official docs:** [Flutter: rpc](https://supabase.com/docs/reference/dart/rpc) · [Database functions](https://supabase.com/docs/guides/database/functions)

## In one sentence
`rpc('name', params: {...})` calls a Postgres function over HTTP and returns whatever it returns, decoded from JSON.

## Why it exists
Creating an account means writing to `auth.users`, `auth.identities` and the app's `users` table, atomically, with rules the client must not be able to bypass. Clients can't (and mustn't) touch the `auth` schema. A function running inside Postgres can, in one transaction.

## How it works
- The function must be in an exposed schema and the caller's role must have `EXECUTE` on it.
- Parameter names in `params` must match the SQL parameter names.
- The return value arrives as `dynamic` (a map, list, number…), so you cast it.
- A Postgres `raise exception` arrives as a `PostgrestException` in Dart.

## In this codebase
`../../../lib/admin/repositories`, trimmed:
```dart
  Future<ImportResult> insertAll(List<AppUser> users) async {
    if (users.isEmpty) return (created: 0, skipped: <String>[]);
    final res = await _db.rpc(
      'import_accounts',
      params: {
        'rows': [
          for (final u in users)
            {
              'campus_id': u.campusId,
              'name': u.name,
              // ...
            },
        ],
      },
    );
    _changed();
    final map = res as Map<String, dynamic>;
    return (
      created: map['created'] as int,
      skipped: List<String>.from(map['skipped'] as List),
    );
```
- `'rows'` matches `import_accounts(rows jsonb)` in the migration.
- The client sends only id, name, role, faculty, department. Email and password are derived **server-side**, so a client can't choose them.
- The SQL returns `jsonb_build_object('created', ..., 'skipped', ...)` (`supabase/migrations/20261126130000_import_accounts_v2.sql:71`), which decodes to the map cast here.
- Errors (e.g. "not allowed" for non-admins) surface in `CsvImportResultScreen._start`'s `catch` (`csv_import_result_screen.dart:37-40`).

The SQL side is explained in [PL/pgSQL functions](../13-postgres/01-plpgsql-functions.md) and [security definer](../13-postgres/02-security-definer-search-path.md).

## Watch out for
- **Return type changed between migrations** (`integer` in v1, `jsonb` in v2). If the database is behind the app, `res as Map` throws. Recognise it: casts on `rpc` results with no version check.
- **Big payloads.** All rows go in one request and one transaction; a 10,000-row CSV is one long call.

## Check yourself
1. **Predict:** A staff user (not admin) triggers the import. What does Dart receive?
2. **Change it:** Rename the Dart key `'rows'` to `'users'`. What happens?
3. **Transfer:** You need "transfer stock between two warehouses" to be all-or-nothing. Client calls or RPC?

<details><summary>Answers</summary>

1. The function raises `not allowed`, so `await _db.rpc(...)` throws a `PostgrestException`; the result screen shows its failed state.
2. PostgREST can't find a function `import_accounts(users)` and returns an error (function not found in schema cache).
3. RPC: one Postgres function doing both updates in one transaction.
</details>
