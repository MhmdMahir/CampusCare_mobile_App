# 90 · Spot-check: potential issues to check

These are **potential issues found by reading the code**, not confirmed bugs. Nothing here was run against the live Supabase project. Confidence: **likely** (the code clearly does this; impact depends on use) · **possible** (depends on conditions) · **worth a look** (depends on things outside the repo).

Each finding ends with **Spot it next time**: the general pattern to recognise in any codebase.

Top three to look at first:
1. RLS policies, table grants and `private.is_admin()` aren't in the repo ([S1](#security)).
2. Multi-step Supabase writes aren't atomic ([D1](#data-consistency)).
3. Any signed-in user lands on the admin UI ([S2](#security)).

## Security

| # | Concept | Location | What might go wrong | How to check | Confidence |
|---|---|---|---|---|---|
| S1 | [RLS](12-supabase/08-rls.md), [migrations](13-postgres/05-migrations-and-db-tests.md) | `supabase/migrations/` (only `import_accounts`) | Tables, RLS policies, grants and `private.is_admin()` exist only in the dashboard. Nobody can review them, and a new environment can't be rebuilt. If any table has RLS off, the public key reads/writes it. | Dashboard → Database → Policies: is RLS on for all 7 tables? Then `supabase db diff` to capture them. | worth a look |
| S2 | [Auth](12-supabase/02-auth-sessions.md) | `lib/shared/screens/login_screen.dart:55-56` | After sign-in, every user goes to `AdminMainPage` regardless of role. Only RLS stops a student's writes. | Sign in as a student account; try Approve/Reject. | likely |
| S3 | [Auth](12-supabase/02-auth-sessions.md) | `lib/shared/screens/login_screen.dart:37-39` | Empty email + password skips auth (marked "Remove before release"). | Confirm it's removed or gated behind `kDebugMode` before release. | likely |
| S4 | [PL/pgSQL](13-postgres/01-plpgsql-functions.md) | `supabase/migrations/20261126130000_import_accounts_v2.sql:40`; rule shown at `lib/admin/screens/accounts/csv_import_result_screen.dart:46` | Initial password = first name + last 5 digits of campus ID. Anyone who knows a student's name and ID can sign in as them until they change it. | Decide: random passwords sent by email, or force reset on first login. | likely |
| S5 | [Query builder](12-supabase/03-query-builder.md) | `../../lib/admin/repositories` | User email interpolated into a PostgREST `.or()` filter string. An email containing `"` or `,` would break the filter. Low risk (emails come from your own table). | Try a test user with an unusual email. | worth a look |
| S6 | [Query builder](12-supabase/03-query-builder.md), [RLS](12-supabase/08-rls.md) | `supabase_repositories.dart:404-415` | Notification privacy is enforced by a *client-side* filter. A crafted request can ask for all notifications unless a policy blocks it. | Check the `notifications` policy uses `auth.jwt() ->> 'email'`. | worth a look |

**Spot it next time:** security rules in the app instead of the database; `security definer`/`service_role` without a visible permission check; passwords derived from public data; `${}` inside query/filter strings.

## Data consistency

| # | Concept | Location | What might go wrong | How to check | Confidence |
|---|---|---|---|---|---|
| D1 | [Transactions](14-sqlite/03-transactions-batches.md), [RPC](12-supabase/06-rpc.md) | `../../lib/admin/repositories` (also `:104-116`, `:119-130`, `:250-266`) | Several separate requests per workflow step. If the 2nd fails, the task exists but the report is still "pending" (and no notifications). The SQLite version wraps the same steps in a transaction. | Turn on airplane mode between steps (or make one insert fail) and inspect rows. Fix: one RPC per workflow step. | likely |
| D2 | [Async](10-dart/01-futures-async-await.md), [Query builder](12-supabase/03-query-builder.md) | `supabase_repositories.dart:20-30`, `lib/shared/services/sqlite_service.dart:440-445` | IDs are "max + 1" computed on the client. Two admins creating at once get the same ID → primary-key error. Also IDs are text: after `R-9999`, `R-10000` sorts *below* it, so the next ID is `R-10000` again. | Create two tasks simultaneously from two devices. For the ordering bug, insert `R-9999` and `R-10000` and call `nextId`. Fix: database sequence/identity, format on display. | likely (ordering, at 10k), possible (race) |
| D3 | [Schema](14-sqlite/04-schema-types-constraints.md) | `sqlite_service.dart:481-506`, `supabase_repositories.dart:35-43` | Reports store the reporter's **name**; notifications look up email by name. Two users with the same name → wrong person notified. | Add two seed users with the same name. Fix: store user id/email on the report. | likely |
| D4 | [Opening & versioning](14-sqlite/01-opening-versioning.md) | `sqlite_service.dart:42-48` | `onUpgrade` drops all tables. Documented and fine while local data is sample-only. | Before any release that keeps real local data, replace with incremental migrations. | likely (by design) |
| D5 | [Constructors](10-dart/03-classes-constructors.md) | `lib/shared/models/app_notification.dart:28` | "Must have a recipient" is only an `assert`, removed in release builds. | Add a `CHECK (recipient_email IS NOT NULL OR recipient_role IS NOT NULL)` in both databases. | possible |

**Spot it next time:** several `await`s that each write; "read max, add one"; joining on a display name; rules that exist only in `assert`.

## Null and error handling

| # | Concept | Location | What might go wrong | How to check | Confidence |
|---|---|---|---|---|---|
| E1 | [Error handling](10-dart/10-error-handling.md) | `lib/admin/screens/review/reject_reason_form_screen.dart:64-69`, `create_task_form_screen.dart:48-65`, `lib/admin/screens/manage/venue_form_screen.dart:34-50` | Writes awaited with no `try/catch`. Offline → unhandled exception, the form just sits there with no message. | Airplane mode, submit a form. | likely |
| E2 | [Null safety](10-dart/02-null-safety.md) | `lib/shared/screens/profile_screen.dart:54-56` | `!` on `getByEmail`. A signed-in auth user with no row in `users` → "Could not load data: Null check operator..." | Sign in with an auth user missing from the `users` table. | possible |
| E3 | [FutureBuilder](11-flutter/08-futurebuilder-dbbuilder.md) | `../../lib/admin/widgets` | `!snap.hasData` is treated as loading. A `load` that returns `null` (e.g. `feedbackFor`) spins forever. Not triggered today. | Wire `feedbackFor` into a `DbBuilder` for a report with no feedback. | worth a look |
| E4 | [Error handling](10-dart/10-error-handling.md) | `widgets.dart:88` | Raw exception text shown to users. | Decide on a friendly message + log for release. | possible |

**Spot it next time:** `await repo.write(...)` with no `catch` in a UI handler; `!` after a lookup; "no data" and "loading" sharing one branch.

## Lifecycle

| # | Concept | Location | What might go wrong | How to check | Confidence |
|---|---|---|---|---|---|
| L1 | [Lifecycle & mounted](11-flutter/03-state-lifecycle-mounted.md) | `lib/shared/screens/login_screen.dart:58,60` | `setState` in `catch` after an `await` without `mounted`. Rare (login screen rarely closes mid-request). | Enable `use_build_context_synchronously`-style review; add `if (!mounted) return;`. | possible |
| L2 | [Lifecycle & mounted](11-flutter/03-state-lifecycle-mounted.md) | `lib/admin/screens/review/create_task_form_screen.dart:44` | `setState` after `await showDatePicker` without `mounted`. | Same fix. | possible |
| L3 | [Forms](11-flutter/10-forms-text-input.md), [Navigation](11-flutter/07-navigation.md) | `create_task_form_screen.dart:72-75` (and other forms using `BottomActions`) | Submit stays enabled during the `await`. A double tap can create two tasks for one report. Login and chat guard against this; forms don't. | Double-tap "Approve & create task" on a slow network. Fix: `_saving` flag → `onPrimary: _saving ? null : _submit`. | possible |
| L4 | [FutureBuilder](11-flutter/08-futurebuilder-dbbuilder.md) | `widgets.dart:57-59` | `DbBuilder` has no `didUpdateWidget`; a parent passing a new `load` keeps old data until the next change. Not triggered by current screens. | Only matters if a screen changes `load` based on its own state. | worth a look |

**Spot it next time:** any line after `await` that touches `context`/`setState`; async button handlers with no busy flag.

## Performance

| # | Concept | Location | What might go wrong | How to check | Confidence |
|---|---|---|---|---|---|
| P1 | [Futures](10-dart/01-futures-async-await.md) | `lib/admin/screens/dashboard/dashboard_screen.dart:51-69` | Six independent queries run one after another (six round trips to Supabase). | Time the dashboard load signed in. Fix: `Future.wait` / record `.wait`. | likely |
| P2 | [Query builder](12-supabase/03-query-builder.md) | `supabase_repositories.dart:76-83` (no limit), `supabase/functions/chat/tools.ts:120` | Supabase returns at most 1,000 rows per request by default. Lists and the AI's workload numbers would silently cap. | Count rows vs what the screen shows once data grows. | worth a look |
| P3 | [Repositories + notifier](11-flutter/09-repository-pattern-change-notifier.md) | `../../lib/admin/repositories` | One global change signal reloads every mounted `DbBuilder` (5 kept-alive tabs) on every write. | Watch network calls after one write. | possible |
| P4 | [Promises & fetch](15-typescript-deno/03-promises-fetch.md) | `supabase/functions/chat/index.ts:40` | No timeout on the LLM call; tool calls run sequentially. | Add `signal: AbortSignal.timeout(20000)`. | possible |

**Spot it next time:** `await` in a row on unrelated calls; list endpoints with no pagination; one notifier for everything.

## Testing gaps

| # | Concept | Location | What might go wrong | How to check | Confidence |
|---|---|---|---|---|---|
| T1 | [Testing](11-flutter/12-testing.md) | `test/` | All Dart tests use SQLite; `supabase_repositories.dart` (~420 lines) has no automated test. Differences between the two implementations (D1, D2) go unnoticed. | Add a test against a local Supabase (`supabase start`) or at least a fake client. | likely |
| T2 | [Deno tests](15-typescript-deno/05-deno-test.md) | `supabase/functions/chat/index.ts` | The 401/403/400 checks have no test. | Serve locally and call with no token / a non-admin token. | possible |

**Spot it next time:** two implementations of one interface with tests for only one.

## Notes

- **`google_maps_flutter`** is a dependency in `pubspec.yaml` but not imported anywhere in `lib/`. Removing it shrinks the build. (Housekeeping, not a bug.)
- **Same literal in three languages:** schema `zhenyu-dev-test` (Dart, TS, SQL) and status names (Dart enums vs `tools.ts:3-4`). Rename one and the others break.
