# Reusable Offline-First Support

CampusCare opens one encrypted SQLite database and starts one foreground synchronization manager. Feature services register the collections they need and use local-first repositories. Reporter uses the same database and queue with a custom handler for its existing Supabase RPCs, history, feedback, and private photos.

## Where the code lives

| File | Responsibility |
| --- | --- |
| `offline_first.dart` | Initializes the database and manager once, registers collections, provides repositories, and closes resources |
| `local_database.dart` | SQLite schema, account-scoped reads and writes, migrations, transactions, encrypted records, queue, and sync metadata |
| `remote_database.dart` | Shared Supabase HTTP transport, filtered and paginated reads, CRUD, RPC, errors, and timeouts |
| `sync_manager.dart` | Connectivity, foreground timers, app resume, single-flight synchronization, queue processing, backoff, and status |
| `offline_repository.dart` | Table configuration, cached reads, atomic writes, Supabase mapping, and conflict recovery |

All five files are under [lib/core/offline_first](../lib/core/offline_first). Platform-specific files open SQLite via FFI on native builds and the SQLite worker on web. `lib/main.dart` reuses Reporter's authenticated connection. `OfflineFirst.initialize` opens SQLite automatically. The existing Auth service signs in and restores, renews, and ends the active session. Register any additional collections in startup before exposing the associated screens.

## SQLite and the Reporter schema

The mapping comes from [standalone SQL and migrations](../backend) and the [shared Reporter contract](../backend/integration/001_shared_reporter_contract.sql). Direct-table mode also uses checked-in [service queries](../lib/reporter/services/reporter_repository.dart) and contract tests. The live Supabase dashboard and management API required credentials unavailable in this session. Live keys, RLS, ERD, Auth, Storage, and RPC deployments remain unverified. The Figma Reporter page and Home frame were accessible and served as design references. This change requires no Supabase migration for Reporter.

| Source | Local mapping |
| --- | --- |
| Standalone `campus_reports.id` or shared `reports.report_id` | `ofs_data_reporter_reports` uses `(account_id, record_id)` as its primary key. The encrypted report snapshot holds the normalized ID, title, details, category, venue, optional coordinates and location ID, and ordered status history. |
| `report_updates`, `cc_reporter_report_details.updates`, or direct report revision fields | Ordered encrypted history in the owning report. Direct mode supplies its existing latest known state. Status stays server-authoritative. |
| `report_feedback` or shared `feedback` | A single encrypted feedback object per report, including integer rating, comment, and timestamp. Shared and standalone modes retain the server's resolved-report and ownership checks. The direct-table mode has no feedback contract. |
| `report_photos`, shared RPC photo data, or private `report-photos` Storage | `ofs_data_reporter_photos` holds the encrypted ordered photo cache, with a composite foreign key to the same account's cached report and cascade on removal. Pending attachments travel with the queued report. |
| Standalone assigned-location and campus RPCs, shared Reporter RPCs, or permitted direct venue/category reads | Account-scoped encrypted catalog snapshots in `local_records`. The report retains its historical location/category identifiers when a venue assignment changes. Direct mode retains its bundled reference map. |
| Supabase Auth and role/profile lookups | Session and tokens stay in the existing secure session store. The app does not mirror the Auth users table. |

UUIDs and routing identifiers use SQLite TEXT. The encrypted JSON payload retains integers, booleans, numeric coordinates, optional fields, UTC timestamps, and nested records. Define defaults, required fields, and validation in a collection's configuration. Match precision-sensitive values with the backend's exact representation, such as a decimal string. Use SQLite foreign keys for relationships where both rows belong in the cache. Only routing keys used by those constraints are indexed outside the encrypted payload.

Each registered collection has `local_sync_status`, `local_updated_at`, `last_synced_at`, `server_version`, and `is_deleted`. These columns never become remote write fields. `ofs_queue` stores an operation ID, account, collection, record ID, operation kind, encrypted payload, base version, status, retry count and date, creation date, and encrypted error details. `ofs_sync` stores the account and collection's last successful sync and last cursor. The default cursor is the last key in a completed snapshot. Custom incremental queries can store their own cursor in this table.

### Upgrading an installation

Keep the same application ID, Supabase origin, schema mode, and browser origin. The SQLite v2 migration adds the shared tables to the existing file. At account restoration or sign-in, a transaction migrates that account's encrypted reports, photos, and queued operations. Failed operations retain their errors and pending operations retain their creation order. Migrated legacy rows are removed in the same transaction that writes their replacements. Drafts, catalogs, and secure sessions retain their existing storage and keys. A photo with no owning cached report stays in its original encrypted store. Old pre-SQLite installs still require the prior release's upgrade procedure.

New collections are created when registered. To evolve one, increment `OfflineSchema.version` and supply an ordered `migrate` callback. The callback and stored version update commit together. Register parent collections before their children. Pulls merge parents first and prune children first. When a collection uses mirrored cascades, match the server's rules for dependent rows and scope.

## Add a collection to a module

Start from an existing table or RPC where you have verified the authorized fields, primary key, defaults, and RLS policies. Here is the direct-select migration pattern using the standalone schema's existing own-report policy. This is a read-only example, since standalone reporters submit through an RPC.

```dart
// Previously: supabase.from('campus_reports').select()
import 'package:campus_care_app/core/offline_first/offline_first.dart';

Future<void> registerStandaloneReportReads() async {
  await OfflineFirst.instance.registerTable(
    const OfflineTable(
      OfflineSchema(
        'standalone_report_reads',
        columns: {'reporter_id', 'title', 'status', 'created_at'},
        requiredColumns: {'reporter_id', 'title', 'status', 'created_at'},
      ),
      remoteTable: 'campus_reports',
      ownerColumn: 'reporter_id',
    ),
  );
}

Future<List<OfflineRecord>> recentReports() {
  final repository =
      OfflineFirst.instance.repository('standalone_report_reads');
  return repository.getAll(orderBy: 'created_at', descending: true, limit: 25);
}
```

Use the application’s existing Reporter repository for Reporter screens. The example shows how to replace a direct table selection in a module. Use `ownerColumn` when the remote ownership column matches the active Auth account ID. For joins or different ownership identifiers, keep the enforced server policy and implement the equivalent authorized RPC or custom mapping.

For a write-enabled collection, add only the permitted `OfflineWrite.create`, `OfflineWrite.update`, and `OfflineWrite.delete` values to `writes`. Set `writableColumns`, `validate` and, when needed, `encode` or `decode`. A create supplies a stable client ID. The default is UUID text. Pass an explicit ID or `createId` for a different key strategy. Add an actual server-controlled, reliably advancing `versionColumn` to enable updates or deletes. The version and all predicates are included in the same PostgREST write, so a concurrent server change causes zero matches. A server-persisted `mutationIdColumn` identifies accepted updates when the response is lost. Its permissions and server behaviour must be checked before enabling it. Keep status, role, calculated, and other protected fields outside `writableColumns`.

```dart
Future<OfflineRecord> add(OfflineRepository repository, OfflineData data) =>
    repository.create(data);

Future<OfflineRecord?> read(OfflineRepository repository, String id) =>
    repository.getById(id);

Future<OfflineRecord> edit(
  OfflineRepository repository, String id, OfflineData changes,
) => repository.update(id, changes);

// Called by the ViewModel after the view confirms the user's deletion.
Future<OfflineRecord> remove(OfflineRepository repository, String id) =>
    repository.delete(id);
```

A write returns a pending local record. An update or delete is accepted only after Supabase confirms the matching row and SQLite commits that confirmation. `repository.status` exposes the active account's queued operations and sync progress. Subscribe in a ViewModel, read the cached records after changes, and remove the listener when the ViewModel is disposed. Use `hasSynced` to distinguish an empty cache from an empty completed pull.

```dart
class ReportsModel extends ChangeNotifier {
  ReportsModel(this.repository) {
    repository.status.addListener(load);
    load();
  }

  final OfflineRepository repository;
  List<OfflineRecord> rows = const [];
  bool hasSynced = false;
  String? error;
  int _request = 0;
  bool _disposed = false;

  Future<void> load() async {
    final request = ++_request;
    try {
      final cached = await repository.getAll(limit: 25);
      final initialized = await repository.hasSynced;
      if (_disposed || request != _request) return;
      rows = cached;
      hasSynced = initialized;
      error = null;
    } catch (_) {
      if (_disposed || request != _request) return;
      error = 'Could not load saved records.';
    }
    notifyListeners();
  }

  Future<void> syncNow() => OfflineFirst.instance.syncNow();

  @override
  void dispose() {
    _disposed = true;
    repository.status.removeListener(load);
    super.dispose();
  }
}

// The screen passes its model to ListenableBuilder and renders loading,
// unavailable, empty, or cached data according to the model's current state.
```

Import `package:flutter/foundation.dart` for the ViewModel and `package:flutter/widgets.dart` or `package:flutter/material.dart` for `ListenableBuilder`. Follow existing Reporter screens for constructor injection and ownership of the ViewModel. Report history uses lazy list rendering.

### Custom RPC and storage workflows

Register an `OfflineSchema` and `SyncJob` with `OfflineFirst.registerCustom`. The module validates input and uses one SQLite transaction for its local projection and `enqueueOperation`. After committing, call `OfflineFirst.instance.sync.changed()`. In the job's `push`, use the existing module service or `remote.rpc(function, parameters, token: context.token)`, then confirm the canonical result. Return a callback that receives the confirmation transaction and updates the local projection. The manager removes the exact queue entry in the same transaction. Use a stable operation ID or a server-verified idempotent contract. Check `context.isCurrent()` before any follow-on request and use the captured authentication context at each step. A `pull` callback handles authorized remote reads for a custom projection. Reporter's `OfflineReporterRepository` and `ReporterLocalStore` show this end to end.

## Sync, recovery, and verification

- Automatic sync runs after session activation, local writes, reconnection, resume, and every 30 seconds while active. Connectivity is a hint. HTTP timeouts and failures also control retry. Manual **Sync now** joins the same in-flight synchronization. There is no scheduler for OS-suspended or terminated apps.
- A transient queued write is retried after 2, 4, 8, 16, 32, and 60 seconds while active, then marked failed for owner action. A temporary transport failure also leaves cached records visible. Manual sync can attempt a deferred write sooner. Reporter exposes the queue, retry, and confirmed discard in its existing Home synchronization sheet.
- Generic updates are version-checked. Generic creates use the stable ID and verify the returned row or a matching replay. A matching stored mutation ID proves an interrupted update. A missing delete response with no durable receipt can be ambiguous and is kept as a conflict. Use an authorized idempotent RPC with server receipts if the module must replay deletes automatically. Review a conflict, then use `keepServer(id)` to discard the rejected local edits and pull the canonical row. `retry(operationId)` retries non-conflict failures using the original base version.
- Newly added modules must configure their own server constraints, conflict rules, and supported actions. The core's default pull uses authorized paginated snapshots, including deletion and visibility reconciliation. A module with a verified incremental endpoint and removal feed can implement a custom pull. Reporter retains its existing authorized snapshots. Query predicates over encrypted business fields run on the cached projection after decryption, so register only data needed on-device.
- For local testing, sync an approved development account, turn off connectivity, create a report and pending feedback on a resolved report, then restart using the same installation. Confirm the records and queue survive. Reconnect and open **Synchronization**. Check the last sync time, canonical workflow status, and one remote row per report ID. Verify account switching, revoked venue handling, and private photo access on a staging project. For web, generate the SQLite WASM binary and worker using `dart run sqflite_common_ffi_web:setup`. Offline startup also needs a cached app shell and available origin storage.

Run `flutter pub get`, `dart format lib test`, `flutter analyze`, `flutter test`, and `flutter build apk --debug` with the Android SDK present. Flutter tests use a real SQLite file and mocked Supabase responses. The SQL suites in `backend/tests` roll back their fixtures and should run on disposable PostgreSQL instances with the matching contracts.

Use a publishable or legacy anonymous key in application configuration. Each online request uses the active user's token and Supabase applies RLS. Never include a service-role key or credentials in the app or repository. Cached sensitive payloads are encrypted, account-scoped, and hidden on sign-out. A user may still see their authorized offline snapshot until the server can communicate a permission change. Avoid caching credentials, staff-only records, and unrestricted bulk data.

```sh
flutter run \
  --dart-define=SUPABASE_URL=https://gxuddxxqlkqkujnatpqi.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_KEY
```

On Windows PowerShell:

```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://gxuddxxqlkqkujnatpqi.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_KEY
```
