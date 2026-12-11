# 01 · Learning path

Read in this order. Each step only needs the steps before it. Tick a box when you can explain the page back in your own words and answer its **Check yourself** without peeking.

Effort: **S** ≈ 15 min · **M** ≈ 30 min · **L** ≈ 45–60 min. Whole path ≈ 20 hours.

## Prerequisite graph

```mermaid
flowchart TD
  subgraph Dart
    D02[Null safety] --> D03[Classes & constructors] --> D04[Enums]
    D01[Futures async/await]
    D06[Collection literals]
    D08[Functions as values]
    D04 --> D05[Records & patterns]
    D08 --> D09[Generics & casts]
    D01 --> D10[Error handling]
    D03 --> D11[Libraries & statics]
    D03 --> D07[Interfaces]
    D01 --> D07
  end
  subgraph Flutter
    F01[Widgets & build] --> F02[StatefulWidget] --> F03[Lifecycle & mounted]
    F01 --> F04[BuildContext] --> F07[Navigation]
    F01 --> F05[Layout] --> F06[Scrolling]
    F03 --> F08[FutureBuilder/DbBuilder] --> F09[Repositories + notifier]
    F02 --> F10[Forms]
    F04 --> F11[Theming]
    F09 --> F12[Testing]
  end
  subgraph SQLite
    S01[Opening & versions] --> S02[? placeholders] --> S03[Transactions] 
    S01 --> S04[Schema & conflicts]
  end
  subgraph Supabase_Postgres["Supabase + Postgres"]
    B01[Client & keys] --> B02[Auth] --> B03[Query builder] --> B04[Joins]
    B03 --> B05[Custom schemas]
    B03 --> B06[RPC] --> P01[PL/pgSQL] --> P04[JSONB]
    P01 --> P02[security definer] --> P03[GRANT/REVOKE] --> B08[RLS] --> P05[Migrations & tests]
    B02 --> B07[Edge functions]
  end
  subgraph TS["TypeScript / Deno"]
    T01[Deno.serve] --> T02[Types & narrowing] --> T03[Promises & fetch] --> T04[LLM tool loop] --> T05[Deno tests]
  end
  D03 --> F01
  D08 --> F01
  D01 --> F08
  D09 --> F08
  D07 --> F09
  D01 --> S01
  D11 --> S01
  D01 --> B01
  D10 --> B02
  D09 --> B06
  B07 --> T01
  D01 --> T03
```

## Reading order

### Part 1: Dart (≈ 5 h)
- [ ] 1. [How Dart thinks](10-dart/00-how-it-thinks.md) · S
- [ ] 2. [Null safety](10-dart/02-null-safety.md) · M
- [ ] 3. [Classes & constructors](10-dart/03-classes-constructors.md) · M
- [ ] 4. [Enhanced enums](10-dart/04-enhanced-enums.md) · S
- [ ] 5. [Futures, async, await](10-dart/01-futures-async-await.md) · L
- [ ] 6. [Collection literals](10-dart/06-collection-literals.md) · S
- [ ] 7. [Functions as values](10-dart/08-functions-closures-tearoffs.md) · M
- [ ] 8. [Records, patterns, switch](10-dart/05-records-patterns.md) · M
- [ ] 9. [Generics & casts](10-dart/09-generics.md) · M
- [ ] 10. [Error handling](10-dart/10-error-handling.md) · M
- [ ] 11. [Libraries, privacy, statics](10-dart/11-libraries-privacy-statics.md) · S
- [ ] 12. [Interfaces & class modifiers](10-dart/07-class-modifiers-interfaces.md) · M

### Part 2: Flutter (≈ 6 h)
- [ ] 13. [How Flutter thinks](11-flutter/00-how-it-thinks.md) · S
- [ ] 14. [Widgets & build](11-flutter/01-widgets-build.md) · M
- [ ] 15. [StatefulWidget & setState](11-flutter/02-stateful-setstate.md) · M
- [ ] 16. [State lifecycle & mounted](11-flutter/03-state-lifecycle-mounted.md) · L
- [ ] 17. [BuildContext & .of](11-flutter/04-buildcontext-inherited.md) · M
- [ ] 18. [Layout & constraints](11-flutter/05-layout-constraints.md) · L
- [ ] 19. [Scrolling, slivers, keep-alive](11-flutter/06-scrolling-slivers.md) · M
- [ ] 20. [Navigation](11-flutter/07-navigation.md) · M
- [ ] 21. [FutureBuilder & DbBuilder](11-flutter/08-futurebuilder-dbbuilder.md) · L
- [ ] 22. [Repositories + change notifier](11-flutter/09-repository-pattern-change-notifier.md) · L
- [ ] 23. [Forms & text input](11-flutter/10-forms-text-input.md) · M
- [ ] 24. [Theming & Material 3](11-flutter/11-theming-material3.md) · S

### Part 3: Local data with SQLite (≈ 2 h)
- [ ] 25. [How SQLite thinks](14-sqlite/00-how-it-thinks.md) · S
- [ ] 26. [Opening & versioning](14-sqlite/01-opening-versioning.md) · M
- [ ] 27. [Parameterized queries](14-sqlite/02-parameterized-queries.md) · M
- [ ] 28. [Transactions & batches](14-sqlite/03-transactions-batches.md) · M
- [ ] 29. [Schema, types, conflicts](14-sqlite/04-schema-types-constraints.md) · M

### Part 4: Supabase and Postgres (≈ 5 h)
- [ ] 30. [How Supabase thinks](12-supabase/00-how-it-thinks.md) · S
- [ ] 31. [Client & API keys](12-supabase/01-client-keys.md) · S
- [ ] 32. [Auth & sessions](12-supabase/02-auth-sessions.md) · M
- [ ] 33. [Query builder](12-supabase/03-query-builder.md) · L
- [ ] 34. [Joins by embedding](12-supabase/04-joins-embedding.md) · S
- [ ] 35. [Custom schemas](12-supabase/05-custom-schemas.md) · S
- [ ] 36. [How Postgres thinks](13-postgres/00-how-it-thinks.md) · S
- [ ] 37. [RPC](12-supabase/06-rpc.md) · M
- [ ] 38. [PL/pgSQL functions](13-postgres/01-plpgsql-functions.md) · L
- [ ] 39. [JSONB](13-postgres/04-jsonb.md) · S
- [ ] 40. [security definer & search_path](13-postgres/02-security-definer-search-path.md) · M
- [ ] 41. [GRANT / REVOKE](13-postgres/03-grant-revoke.md) · S
- [ ] 42. [Row Level Security](12-supabase/08-rls.md) · L
- [ ] 43. [Migrations & DB tests](13-postgres/05-migrations-and-db-tests.md) · M

### Part 5: The AI edge function (≈ 2 h)
- [ ] 44. [Edge Functions](12-supabase/07-edge-functions.md) · M
- [ ] 45. [How TS/Deno thinks](15-typescript-deno/00-how-it-thinks.md) · S
- [ ] 46. [Deno.serve handler](15-typescript-deno/01-deno-serve-handler.md) · S
- [ ] 47. [Types & narrowing](15-typescript-deno/02-types-narrowing.md) · M
- [ ] 48. [Promises & fetch](15-typescript-deno/03-promises-fetch.md) · S
- [ ] 49. [LLM tool loop](15-typescript-deno/04-llm-tool-loop.md) · M
- [ ] 50. [Deno tests](15-typescript-deno/05-deno-test.md) · S

### Part 6: Tie it together (≈ 1.5 h)
- [ ] 51. [Testing (Flutter)](11-flutter/12-testing.md) · M
- [ ] 52. Re-read the [end-to-end trace](00-big-picture.md#one-feature-end-to-end-admin-approves-a-report). Every hop should now make sense. · S
- [ ] 53. Work through the [spot-check](90-spot-check.md) and verify three findings yourself. · L
