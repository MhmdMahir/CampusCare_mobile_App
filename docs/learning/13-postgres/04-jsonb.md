# JSONB: passing structured data into and out of SQL

**Technology:** PostgreSQL  
**Category:** core  
**Builds on:** [PL/pgSQL functions](01-plpgsql-functions.md), [RPC](../12-supabase/06-rpc.md) · **Mental model:** [Describe the set you want](00-how-it-thinks.md#1-describe-the-set-you-want-not-the-loop)  
**Official docs:** [JSON functions and operators](https://www.postgresql.org/docs/current/functions-json.html)

## In one sentence
`jsonb` is Postgres's binary JSON type; operators like `->>` read fields out of it and functions like `jsonb_build_object` build it.

## Why it exists
The Dart app sends a *list of rows* to one function. Postgres function parameters are typed, so the simplest way to accept "an array of objects with varying optional fields" is one `jsonb` parameter, then unpack it inside.

## How it works
| Expression | Gives |
|---|---|
| `j -> 'k'` | field as `jsonb` |
| `j ->> 'k'` | field as `text` (null if missing) |
| `jsonb_array_elements(j)` | one row per array element |
| `jsonb_build_object('a', 1, 'b', x)` | a JSON object |
| `jsonb_build_array(...)` / `to_jsonb(x)` | array / convert any value |

Extraction returns `NULL` (not an error) when the shape doesn't match, so always `coalesce`.

## In this codebase
Unpacking, `supabase/migrations/20261126130000_import_accounts_v2.sql:24-27`:
```sql
  for r in select * from jsonb_array_elements(rows) loop
    cid := trim(coalesce(r ->> 'campus_id', ''));
    nm := trim(coalesce(r ->> 'name', ''));
    rl := coalesce(r ->> 'role', '');
```

Building metadata for the auth user, `:51-52`:
```sql
      jsonb_build_object('provider', 'email', 'providers', jsonb_build_array('email'), 'role', rl),
      jsonb_build_object('name', nm), now(), now(),
```

Returning a result to Dart, `:71`:
```sql
  return jsonb_build_object('created', created, 'skipped', to_jsonb(skipped));
```
On the Dart side this decodes to `Map<String, dynamic>` with `created: int`, `skipped: List` ([RPC](../12-supabase/06-rpc.md)).

Optional fields pass straight through: `r ->> 'faculty'` is `NULL` for staff (`:66`).

## Watch out for
- **Silent nulls.** A typo like `r ->> 'campusId'` gives `NULL`, so every row is skipped with no error. Recognise it: `->>` keys that must match another language's spelling.

## Check yourself
1. **Predict:** Dart sends `{'campus_id': 12345, ...}` (an int, not a string). What does `r ->> 'campus_id'` give?
2. **Transfer:** Return both a count and a list of new user IDs from a function. Write the `return`.

<details><summary>Answers</summary>

1. The text `'12345'`. `->>` converts scalars to text, so the regex still passes.
2. `return jsonb_build_object('created', n, 'ids', to_jsonb(ids));` where `ids uuid[]`.
</details>
