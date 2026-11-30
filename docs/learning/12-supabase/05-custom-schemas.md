# Custom schemas (`zhenyu-dev-test`)

**Technology:** supabase_flutter 2.18.3 · Postgres  
**Category:** used in passing (but affects every query)  
**Builds on:** [Query builder](03-query-builder.md) · **Mental model:** [Postgres with an automatic HTTP API](00-how-it-thinks.md#1-its-postgres-with-an-automatic-http-api)  
**Official docs:** [Using custom schemas](https://supabase.com/docs/guides/api/using-custom-schemas)

## In one sentence
All of this app's tables live in a Postgres schema called `zhenyu-dev-test` instead of the default `public`, so every client call selects that schema first.

## Why it exists
A schema is a namespace inside one database. A per-developer schema lets several people share one Supabase project without stepping on each other's tables.

## How it works
Per the docs, three steps are all required:
1. Create the schema.
2. Add it under **Exposed schemas** in the API settings.
3. `GRANT` usage and table privileges to `anon`, `authenticated`, `service_role`.

Then the client calls `.schema('name')`, or sets it once (`db: { schema }` in supabase-js).

## In this codebase
`../../../lib/admin/repositories`
```dart
const supabaseSchema = 'zhenyu-dev-test';

SupabaseQuerySchema get _db => Supabase.instance.client.schema(supabaseSchema);
```
`supabase/functions/chat/index.ts:4` and `:17-20`:
```ts
const SCHEMA = 'zhenyu-dev-test';
```
```ts
  const sb = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_ANON_KEY')!, {
    global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } },
    db: { schema: SCHEMA },
  });
```
In SQL the name needs double quotes because of the hyphens: `"zhenyu-dev-test".users` (`supabase/migrations/20261126130000_import_accounts_v2.sql:34`).

## Watch out for
- **The name is hard-coded in three languages** (Dart, TS, SQL). Moving to a production schema means editing all of them. Recognise it: the same literal in several files.
- **A dev-named schema in production** would be confusing. Decide before release.
- **Grants live outside this repo**: if a new table isn't granted, queries fail with permission errors even though RLS looks right.

## Check yourself
1. **Predict:** Remove `.schema(supabaseSchema)` from `_db`. Which schema do queries now hit?
2. **Transfer:** Name one reason to keep app tables out of `public`.

<details><summary>Answers</summary>

1. `public`, where these tables presumably don't exist, so requests fail ("relation does not exist" / not found).
2. Isolation: separate environments or developers in one project, or keeping internal tables away from the default exposed schema.
</details>
