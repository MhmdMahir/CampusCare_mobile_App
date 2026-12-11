# Migrations and database tests

**Technology:** Supabase CLI migrations, plain-SQL tests  
**Category:** core  
**Builds on:** [GRANT/REVOKE](03-grant-revoke.md), [RLS](../12-supabase/08-rls.md) · **Mental model:** [Schema changes are code](00-how-it-thinks.md#4-schema-changes-are-code-applied-in-order)  
**Official docs:** [Deploy database migrations](https://supabase.com/docs/guides/deployment/database-migrations) · [Testing overview](https://supabase.com/docs/guides/local-development/testing/overview)

## In one sentence
A migration is a timestamped SQL file that changes the database once, in order; a database test runs SQL against it and fails loudly if a rule breaks.

## Why it exists
If the schema only exists in a dashboard, nobody can review it, recreate it, or know what changed. Migrations make the database reproducible from git.

## How it works
- `supabase migration new name` creates `supabase/migrations/<timestamp>_name.sql`.
- Apply locally with `supabase migration up` or `supabase db reset`; deploy with `supabase db push`.
- `supabase db diff` captures changes you made in the dashboard into a migration.
- Never change the remote DB directly once you use migrations: history gets out of sync and `db push` fails.
- Tests: pgTAP (`supabase test db`) or plain SQL with `assert`, run inside `begin; ... rollback;` so they leave no data.

## In this codebase
Two migrations, the second fixing the first's contract:
- `supabase/migrations/20261126120000_import_accounts.sql`: returns `integer`.
- `supabase/migrations/20261126130000_import_accounts_v2.sql`: `drop function`, recreate returning `jsonb` with a `skipped` list, re-grant.

The test, `supabase/tests/import_accounts_test.sql:1` and `:19-27` (trimmed):
```sql
begin;
```
```sql
  set local role authenticated;
  res := "zhenyu-dev-test".import_accounts(
    '[{"campus_id":"9900001","name":"Test One","role":"student"},
      {"campus_id":"9900002","name":"Test Two","role":"staff","department":"IT"}]'::jsonb
  );
  reset role;
  assert (res ->> 'created')::int = 2, 'creates_rows: expected 2, got ' || res::text;
```
- `begin` (and a rollback at the end) keeps the test from leaving accounts behind.
- `set local role authenticated` + the JWT claims set at `:3-10` impersonate an admin through the real permission path.
- `assert` with a message names which case failed.

## Watch out for
- **Only one function is under migration control.** Tables, RLS policies, `private.is_admin()` and grants for tables were made elsewhere. A fresh project can't be rebuilt from this repo. See [spot-check](../90-spot-check.md#security).
- **Editing an applied migration** does nothing to databases that already ran it. Add a new migration instead (as v2 does).

## Check yourself
1. **Predict:** You edit `20261126120000_import_accounts.sql` after it was pushed and run `db push` again. What changes on the server?
2. **Transfer:** You created a table in the dashboard last week. How do you get it into git?

<details><summary>Answers</summary>

1. Nothing: that migration is already recorded as applied. Your edit only affects fresh databases, so environments drift.
2. `supabase db diff -f add_my_table` (against the linked project), review the generated SQL, commit it.
</details>
