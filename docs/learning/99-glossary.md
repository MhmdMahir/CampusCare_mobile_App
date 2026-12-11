# 99 · Glossary

| Term | Meaning | Page |
|---|---|---|
| **anon / authenticated / service_role** | Postgres roles Supabase uses for signed-out, signed-in, and backend (secret key) requests. | [Client & keys](12-supabase/01-client-keys.md) |
| **assert** | A check that runs only in debug builds. | [Error handling](10-dart/10-error-handling.md) |
| **async / await** | Mark a function as returning a Future; pause until a Future completes. | [Futures](10-dart/01-futures-async-await.md) |
| **batch** | sqflite: queue many statements, run them in one call. | [Transactions](14-sqlite/03-transactions-batches.md) |
| **BuildContext** | A widget's position in the tree, used for `.of` lookups. | [BuildContext](11-flutter/04-buildcontext-inherited.md) |
| **cascade `..`** | Call a method on an object and return the object, not the result. | [Collection literals](10-dart/06-collection-literals.md) |
| **closure** | A function that remembers variables from where it was written. | [Functions](10-dart/08-functions-closures-tearoffs.md) |
| **constraints** | Min/max size a parent gives a child during layout. | [Layout](11-flutter/05-layout-constraints.md) |
| **DbBuilder** | This app's widget: FutureBuilder + reload on `Repos.changes`. | [FutureBuilder](11-flutter/08-futurebuilder-dbbuilder.md) |
| **dispose** | Last State lifecycle method; free controllers, remove listeners. | [Lifecycle](11-flutter/03-state-lifecycle-mounted.md) |
| **Edge Function** | TypeScript HTTP handler hosted by Supabase on Deno. | [Edge functions](12-supabase/07-edge-functions.md) |
| **embedding** | `select('*, reports(...)')`: PostgREST join via foreign key. | [Joins](12-supabase/04-joins-embedding.md) |
| **enhanced enum** | An enum with fields/methods, e.g. a `label`. | [Enums](10-dart/04-enhanced-enums.md) |
| **factory constructor** | A constructor that returns an instance it builds itself, e.g. `fromMap`. | [Constructors](10-dart/03-classes-constructors.md) |
| **Future** | A value (or error) that arrives later. | [Futures](10-dart/01-futures-async-await.md) |
| **FutureBuilder** | Widget that rebuilds as a Future goes loading → data/error. | [FutureBuilder](11-flutter/08-futurebuilder-dbbuilder.md) |
| **GRANT / REVOKE** | Give/take a role's permission on a table or function. | [GRANT](13-postgres/03-grant-revoke.md) |
| **interface** | A set of members a class promises to provide (`implements`). | [Interfaces](10-dart/07-class-modifiers-interfaces.md) |
| **JSONB** | Postgres binary JSON type; `->>` reads a field as text. | [JSONB](13-postgres/04-jsonb.md) |
| **JWT** | Signed token proving who the user is; sent with every Supabase request. | [Auth](12-supabase/02-auth-sessions.md) |
| **keep-alive** | Stop a scrolled-away child (or tab page) from being disposed. | [Scrolling](11-flutter/06-scrolling-slivers.md) |
| **late** | A non-null variable initialised later (or lazily). | [Null safety](10-dart/02-null-safety.md) |
| **migration** | Timestamped SQL file that changes the schema once. | [Migrations](13-postgres/05-migrations-and-db-tests.md) |
| **mounted** | True while a State is in the tree; check after `await`. | [Lifecycle](11-flutter/03-state-lifecycle-mounted.md) |
| **narrowing** | TypeScript refining a type after a runtime check. | [Types & narrowing](15-typescript-deno/02-types-narrowing.md) |
| **Navigator** | Stack of routes: push, pop, replace. | [Navigation](11-flutter/07-navigation.md) |
| **null safety** | Types can't be null unless marked `?`. | [Null safety](10-dart/02-null-safety.md) |
| **pattern** | Syntax that matches and destructures values, e.g. `final (a, b) = r`. | [Records & patterns](10-dart/05-records-patterns.md) |
| **PL/pgSQL** | Postgres's procedural language for functions. | [PL/pgSQL](13-postgres/01-plpgsql-functions.md) |
| **PostgREST** | Service that turns Postgres tables into a REST API. | [Query builder](12-supabase/03-query-builder.md) |
| **Promise** | JavaScript's Future. | [Promises & fetch](15-typescript-deno/03-promises-fetch.md) |
| **publishable key** | Public Supabase key safe to ship; limited by RLS. | [Client & keys](12-supabase/01-client-keys.md) |
| **record** | Anonymous immutable tuple, e.g. `(created: 1, skipped: [])`. | [Records & patterns](10-dart/05-records-patterns.md) |
| **repository** | Interface screens use for data, hiding SQLite vs Supabase. | [Repositories](11-flutter/09-repository-pattern-change-notifier.md) |
| **RLS** | Row Level Security: per-row policies Postgres adds to every query. | [RLS](12-supabase/08-rls.md) |
| **RPC** | Calling a Postgres function over HTTP with `rpc()`. | [RPC](12-supabase/06-rpc.md) |
| **search_path** | Where Postgres looks up unqualified names. | [security definer](13-postgres/02-security-definer-search-path.md) |
| **secret key** | Supabase backend key that bypasses RLS. Never in the app. | [Client & keys](12-supabase/01-client-keys.md) |
| **security definer** | Function runs with its owner's privileges. | [security definer](13-postgres/02-security-definer-search-path.md) |
| **setState** | Change State data and schedule a rebuild. | [StatefulWidget](11-flutter/02-stateful-setstate.md) |
| **sliver** | A scrollable piece inside a `CustomScrollView`. | [Scrolling](11-flutter/06-scrolling-slivers.md) |
| **tear-off** | A method referenced without calling it, e.g. `Repos.venues.insert`. | [Functions](10-dart/08-functions-closures-tearoffs.md) |
| **TextEditingController** | Holds a TextField's text. | [Forms](11-flutter/10-forms-text-input.md) |
| **ThemeData / ColorScheme** | App-wide colours and text styles. | [Theming](11-flutter/11-theming-material3.md) |
| **tool calling** | LLM asks your code to run a function, then uses the result. | [LLM tool loop](15-typescript-deno/04-llm-tool-loop.md) |
| **transaction** | Group of writes that all commit or all roll back. | [Transactions](14-sqlite/03-transactions-batches.md) |
| **ValueNotifier** | Holds one value; notifies listeners when it changes. | [Repositories](11-flutter/09-repository-pattern-change-notifier.md) |
| **whereArgs / `?`** | Values passed separately from SQL text (prevents injection). | [Parameterized queries](14-sqlite/02-parameterized-queries.md) |
| **widget** | Immutable description of part of the UI. | [Widgets](11-flutter/01-widgets-build.md) |
