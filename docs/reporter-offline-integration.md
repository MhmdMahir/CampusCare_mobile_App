# CampusCare reporter integration

The Admin (`zhenyu`) and Maintenance (`huixin`) branches target the supplied Supabase project and share the normalized `users`, `reports`, `categories`, `venues` and `feedback` tables. The older reporter branch ships a different, standalone schema. The app defaults to the shared contract so reports reach the Admin workflow. The standalone contract remains available for deployments that already use it.

## Start here

1. Use a development Supabase project with the CampusCare schema that matches your branch. Follow [Startup and configuration](#startup-and-configuration) if the reporter contract or your test account and venue assignment still need to be set up.
2. In the Supabase project's **Connect** dialog, copy the **Project URL** and **Publishable key**. Use an approved student or staff account. [Supabase API keys](https://supabase.com/docs/guides/getting-started/api-keys)
3. Start an Android emulator or connect a device. Run these commands from the folder containing `pubspec.yaml`.

```sh
flutter doctor
flutter pub get
flutter devices
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

In Android Studio, put the two `--dart-define` arguments in **Run → Edit Configurations → Additional run args** and use `lib/main.dart` as the entry point. Add a schema-mode flag only if your development project uses that contract.

For Chrome, generate the SQLite worker and WebAssembly binary before the first run or build. A fixed port keeps the browser's local database on the same origin across runs.

```sh
dart run sqflite_common_ffi_web:setup
flutter run -d chrome --web-port 8080 --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

Deploy both generated files, `sqlite3.wasm` and `sqflite_sw.js`, with the web build. Use HTTPS or localhost and regenerate these files after updating the SQLite dependencies.

## Inspect local and remote data

1. Sign in while online and use **Sync now** in **Synchronization** so the app has a saved session, assigned locations, and categories. To open the synchronization sheet, tap the connection status on **Home**.
2. Turn off Wi-Fi and mobile data on the test device, then create and submit a report with a unique title. Keep USB connected if you plan to inspect the SQLite file. Find it in **My reports** and in the synchronization queue. Those screens show readable data from the encrypted SQLite cache. You can restart the app while offline to check that it restores the session and the pending report.
3. For the raw SQLite rows on an Android debug build, open **View → Tool Windows → Device Explorer** and save a copy of `/data/data/com.campuscare.app.campus_care_app/files/campuscare-<namespace>.sqlite`. If the device shows a matching `-wal` file, copy it alongside the database under the same basename. Open the copy with the `sqlite3` CLI in read-only mode, for example `sqlite3 -readonly campuscare-local.sqlite` if you saved it under that name. The app bundles SQLite through FFI, so Android Studio's Database Inspector cannot attach to it. [Device Explorer](https://developer.android.com/studio/debug/device-file-explorer) · [Database Inspector](https://developer.android.com/studio/inspect/database)
4. Run this read-only SQLite query to inspect the record IDs and encrypted payload sizes. Before sync, the report UUID appears as `report:<uuid>` in the account's `queue-…` store.

```sql
SELECT store_name, record_id, length(payload) AS encrypted_length
FROM local_records
ORDER BY store_name, record_id;
```

5. On a separate online computer or browser, open **Table Editor → public.reports** in the same Supabase project. Filter by the unique title or the UUID from SQLite. The report should be absent before sync. Reconnect the test device, tap **Sync now**, and refresh the table. Verify that the queue entry is gone, the SQLite `reports-…` store has the report, and Supabase shows one row. The standalone schema uses `public.campus_reports` with an `id` column. The shared schema uses `public.reports.report_id`. [Supabase Table Editor](https://supabase.com/docs/guides/api/creating-routes)

To see decoded local report fields in the Flutter debugger, set a breakpoint at the return statement in `ReporterLocalAccount.reports()` in [`reporter_local_store.dart`](../lib/reporter/database/reporter_local_store.dart). Open **My reports** and inspect `byId` for the signed-in account.

## Startup and configuration

1. Review the live Supabase schema, existing access policies, triggers, functions and data before selecting the migration path. For the Admin/Maintenance schema, apply `backend/integration/001_shared_reporter_contract.sql` in staging. It checks the expected shared columns and requires RLS to be enabled on users, reports and feedback and adds narrowly scoped reporter RPCs, campus/map and venue assignment relationships where missing, and private supplemental report metadata for history and photos. It preserves the existing business tables, records, and policies. If your live schema has different campus or assignment columns, reconcile those before proceeding. For a known standalone reporter deployment, apply only the missing ordered `backend/schema.sql` and migrations 001–003, then add `--dart-define=CAMPUSCARE_LEGACY_REPORTER_SCHEMA=true` when running. The two contracts use different local caches so they cannot mix records.
2. In Supabase Auth, enable the Email provider. Enable user signup and email confirmation if the institution permits self-registration. Set the Auth Site URL and approved redirect URLs to an institution-controlled address. Configure email delivery and configure the password reset template to display `{{ .Token }}` for the in-app reset code flow.
3. Link each approved reporter’s Auth UUID to `users.auth_id` with an active student or staff role. Assign venues through `venue_assignments` using the corresponding `users.user_id`. The standalone schema uses `reporter_profiles` and `reporter_location_assignments`. The reporter signup form creates a Supabase Auth user, subject to project settings. Staff status and venue access require administrator approval.
4. Install Flutter 3.47.9 and run `flutter pub get`. Use the project API URL and its public publishable or legacy anon key.

   ```sh
   flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLIC_KEY
   ```

   Use the default flags for the shared RPC contract. For the direct shared-table contract, append `--dart-define=CAMPUSCARE_DIRECT_SHARED_SCHEMA=true` only when your deployment has the corresponding schema and permissions configured.

The live dashboard requires project access. The shared contract was verified against a disposable PostgreSQL schema modeled from the repository’s Admin/Maintenance code and fixtures. The live login, schema, Auth settings, Storage policies, triggers, and records could not be inspected with the available access. The new reporter attachments are private RPC-managed records. Existing shared `reports.photo_url` values remain intact. The shared reporter client does not consume previous external photo URLs, which need a verified Storage integration if they must be shown.

## Architecture and storage

- `lib/main.dart` validates configuration and initializes the Supabase HTTPS client, secure storage, the local database, and the offline repository. The HTTP client accepts public project keys. The developer environment should provide the public key through build configuration. Keep service-role and secret keys on trusted servers.
- `reporter/views` renders the existing Material 3 screens. Provider constructs and exposes ChangeNotifier view models for the session, dashboard, report editor, report detail, registration, and feedback. Screen routes handle navigation and dialog state.
- `reporter/repositories/offline_reporter_repository.dart` provides the application's data access and owns the synchronization loop. The cloud repository in `services/reporter_repository.dart` maps PostgREST operations to the existing schema. `services/supabase_reporter_auth.dart` handles signup, password sign-in, token refresh, password reset and sign-out. `services/supabase_api.dart` centralizes HTTP handling.
- `reporter/database/local_database.dart` creates the versioned SQLite database. Native platforms store `campuscare-<namespace>.sqlite` in the app support directory. On web, the SQLite WASM worker persists database files in IndexedDB. The `local_records` table uses `(store_name, record_id)` as its primary key. Each Supabase origin and schema mode has a separate file. Account-specific stores hold drafts, reports, photos, catalogs and queued changes.
- Signed-in reporter payloads remain AES-GCM encrypted with authenticated store and record identifiers. The encryption key and saved session still use secure storage. Browser storage is origin-scoped. Clearing it removes the local cache and unsent work, and an offline web restart also requires the browser to have cached the application shell.
- `ReporterSessionViewModel` restores the saved session before rendering an account. A returning user can work offline using that account's local cache. A first sign-in, account switch, signup and password reset require an online connection. Refresh tokens rotate when Supabase renews the session. Sign-out clears the saved session and closes the account's navigation stack, while its encrypted queued changes remain available when that user signs in again. Supabase is asked to revoke the session when reachable. A revoked or expired online session requires sign-in again.

## ERD and permissions

Shared relationships use the existing normalized report. The standalone deployment has its own [reporter ERD](tarumt-reporter.md#assign-campus-locations).

```mermaid
erDiagram
    AUTH_USERS o|--o| USERS : authenticates
    USERS ||--o{ REPORTS : owns
    CATEGORIES ||--o{ REPORTS : classifies
    VENUES ||--o{ REPORTS : locates
    CAMPUSES o|--o{ VENUES : contains
    USERS ||--o{ VENUE_ASSIGNMENTS : receives
    VENUES ||--o{ VENUE_ASSIGNMENTS : allows
    REPORTS ||--o| FEEDBACK : receives
    REPORTS ||--o| CC_REPORTER_REPORT_DETAILS : records
```

The shared RPCs resolve the active student/staff profile from `auth.uid()` and scope every report, attachment and feedback access to its owner. Writes derive the user and venue fields on the server. The migration leaves existing shared-table RLS policies in place. Review their direct-table permissions in staging separately. The reporter client cannot set report status. Admin moves reports through the existing shared workflow, and a trigger captures later changes. Reports predating that trigger show the latest recorded outcome and timestamp from the canonical report row.

## Upgrading an existing installation

Update in place using the same app ID, Supabase URL, schema mode, and browser origin if applicable. Existing SQLite caches carry forward. If your installation predates SQLite, sync any queued changes before upgrading. The current version creates a fresh reporter cache when no SQLite database exists, and unsynced drafts and reports from older reporter caches are unavailable in this version.

## Operations

| Entity | Flutter entry points and local operations | Supabase operation |
| --- | --- | --- |
| Session and profile | `ReporterSessionViewModel` → `OfflineReporterRepository.restore/signIn/endSession` → `ReporterSessionStore` reads, replaces, or clears the saved session. `RegistrationViewModel` handles signup validation. | Supabase Auth signup, token and recovery endpoints. Cloud profile lookup reads the role for the verified Auth user. Admin provisions and changes roles. |
| Draft and report | `ReportFormViewModel` restores and upserts the active draft, then queues it with a stable UUID. The local transaction removes the draft when queueing succeeds. `ReporterHomeViewModel` and `ReportDetailViewModel` read cached reports. Reports filter by status and search title, venue, category and reference locally. | `cc_submit_report` writes to shared `reports` with the existing category and venue IDs. `cc_reporter_reports` reads reports with feedback and history. The repository queries reports with embedded status and feedback and paginates reads. Existing reports are read-only for reporters. |
| Report progress | The detail and notification screens read the history embedded in the report cache. A completed cloud refresh replaces the local snapshot, including removal of cloud rows that are no longer returned. | The shared Admin updates `reports.status`; the SQL trigger appends the observed transition and any rejection reason. The standalone contract uses `advance_campus_report`. |
| Campus, venue, assignment and map | The report editor filters cached locations by campus, block, floor and room. The campus map reads cached geometry and assigned venues. Each successful sync replaces assignment/map snapshots. | `cc_reporter_categories` reads the shared catalog. `cc_reporter_locations` joins `venue_assignments` to existing `venues` and `campuses`, and `cc_reporter_campuses` returns published geometry. Only a trusted operator can create, change, or remove catalog rows and assignments. |
| Feedback | `FeedbackViewModel` validates a 1–5 rating and optional comment. The repository queues it and displays the pending response locally with a provisional timestamp. Successful synchronization replaces it with the actual server response. | `cc_submit_feedback` uses the existing shared `feedback` table, which records the authenticated reporter, report, rating, optional comment, and server timestamp. Only the owner of a resolved report can insert feedback. Repeated submission preserves the first response. |
| Photos | The report editor stages up to three supported images. Photos travel in the queued report payload. Previously submitted photos are cached on first view and available offline once downloaded. | `cc_submit_report` saves photos in the report transaction. `cc_reporter_photos` returns them in upload order. Read queries order private report photos by position under their owner policy. |
| Pending changes | The synchronization sheet displays failed or queued work and lets the reporter retry or discard a rejected local operation. Discard removes only the local queue record. | The synchronization service sends pending mutations and only acknowledges an operation after reading the canonical cloud row. |

Deleting cloud reports, editing a submitted report, changing an existing feedback response and managing locations are outside reporter permissions. Those operations are not exposed through the mobile reporter UI.

## Synchronization and conflicts

The app reads the local cache first. A connection change, the periodic refresh, or **Sync now** starts synchronization. A single run per repository sends queued work in creation order. HTTP timeouts, rate limits and server errors keep work queued. Assignment rejection or other definitive validation errors appear in Synchronization for retry or discard. A successful operation replaces the local report snapshot and removes the queue entry in one local transaction.

Stable report UUIDs and the server's insert-on-conflict logic make replay safe after an interrupted connection. The feedback key is the report ID and the first accepted response wins. Server status, history, assigned names and coordinates win over local values. A report saved against a location revoked in the meantime remains visible as a local failure until the reporter resolves it. If assignment names or coordinates change before submission, the database uses the current assigned location. If an existing assignment changes after a report was accepted, the saved report snapshot keeps its historical location.

## Campus map publication

Administrators store each campus's GeoJSON in `campuses.map_geojson` (shared) or `reporter_campuses.map_geojson` (standalone) using the SQL Editor or a trusted backend. Supply a GeoJSON FeatureCollection with one Polygon feature whose `properties.kind` is `boundary`. Include optional polygons and LineStrings for grounds, buildings and paths. Coordinates are `[longitude, latitude]`. Set a top-level `attribution` string when source data requires attribution. The app uses assigned venue coordinates from the database for markers and ignores standalone Point features in shared-mode geometry. If a campus has no valid published map, the app shows its assigned venue list. For the shared catalog, set `venues.campus_id` to the campus ID and insert the authorized user's `user_id` and the existing `venue_id` into `venue_assignments`. [Standalone catalog setup and examples](tarumt-reporter.md#assign-campus-locations)

## Checks

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
dart run sqflite_common_ffi_web:setup
flutter build web
```

To verify authorization on a disposable database, run `psql -v ON_ERROR_STOP=1 -f backend/tests/shared_reporter_integration.sql` after applying the shared contract. Use `backend/tests/reporter_integration.sql` for the standalone contract. It creates temporary fixtures, checks ownership and privileges, verifies report/photo/history/feedback behavior, and rolls back. Application tests use an isolated local database file and simulated Supabase responses for connection loss, account switching and replay. Staging smoke tests should use two issued accounts and actual confirmation and recovery emails.
