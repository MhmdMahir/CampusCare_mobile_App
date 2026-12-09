# TAR UMT KL Campus map and reporter module

## Switch to the branch and run

Save or commit any local work you want to keep before switching branches. In the project root, run:

```sh
git fetch origin
git switch mahir_reporter_feature
git pull --ff-only origin mahir_reporter_feature
flutter pub get
```

If Git does not have a local branch yet, use `git switch --track origin/mahir_reporter_feature` after fetching. For a fresh checkout:

```sh
git clone --branch mahir_reporter_feature https://github.com/MhmdMahir/CampusCare_mobile_App.git
cd CampusCare_mobile_App
flutter pub get
```

1. In Android Studio, install the Flutter plugin and configure the Flutter SDK. The project metadata uses Flutter 3.47.9 and the app requires Dart ^3.12.0.
2. Open the folder containing `pubspec.yaml`. In **SDK Manager**, install Android SDK Platform 36. The app supports Android API 24 and later. Run `flutter doctor` to check the SDK, Java and licenses.
3. In **Device Manager**, start an emulator or connect an Android phone with USB debugging enabled.
4. Select the device and click **Run** with `lib/main.dart` as the Flutter entry point. Set the launch flags for the database configuration or use `flutter run --dart-define=CAMPUSCARE_DEMO=true` from the project terminal.

## Reporter workflow

Launch demo mode with `flutter run --dart-define=CAMPUSCARE_DEMO=true`. Choose **Continue as demo student** or **Continue as demo staff**. Each role has its own reports and feedback saved on the device. Demo reports include pending, in-progress, rejected and resolved examples. New demo submissions stay pending.

1. On **Home**, choose **Create a report** or use the **New report** navigation action. Open **Campus Issue Map** from the toolbar to search for a campus venue, pan or zoom, use **Fit entire campus**, or open the report form from the map. In demo mode, **Report here** also preselects the map pin.
2. Enter a category and short title. In shared mode, select an assigned campus, block, floor and room or area. Demo mode uses the bundled campus venues and map picker. Enter a description and optionally select up to three JPG or PNG photos of up to 1 MiB each.
3. **Review report** lets you check and edit the details. **Submit report** creates a pending report and opens the confirmation screen with its reference. Choose **View report** to track it or **Back to home**.
4. **My reports** supports text search and status filters. Map pins show a venue summary, a searchable list of reports at that location, and report details. **Show on campus map** in a report’s progress screen returns to the report’s location.
5. Pending and in-progress reports have a progress timeline. Rejected reports show the administrator’s reason. Resolved reports show the outcome and offer one optional star rating and comment.
6. Open **Notifications** from the Home or Reports toolbar, or from **Profile**, to see the in-app inbox. In shared mode the dashboard checks for updates every 30 seconds while active. Pull down to refresh for an immediate check.

The [Material 3 Reporter Figma canvas](https://www.figma.com/design/TRfyhBgQhBf2XbBYvwZSKz/MAD-app?node-id=1-417) provides the visual reference. Map screenshots in Figma show illustrative geography. The app uses the real campus boundary, venues, and report data.

## Campus map

Shared builds render the administrator-published campus GeoJSON and assigned venues cached from Supabase. The demo map uses real latitude and longitude with `flutter_map`. Its bundled vector snapshot includes mapped roads, walking paths, building footprints, sports facilities and 81 named locations. This keeps the map available offline without an API key. The camera centre stays inside the campus polygon, and the map masks surrounding areas outside it. The map shows reports whose saved coordinates fall inside that boundary. Shared reports at other campuses remain available in **My reports**.

The boundary follows [OpenStreetMap way 421754739](https://www.openstreetmap.org/way/421754739), the mapped TAR UMT Kuala Lumpur campus. Detail and boundaries follow the available OpenStreetMap coverage at the time of the snapshot. Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL](https://opendatacommons.org/licenses/odbl/1-0/).

To refresh the snapshot, fetch [the campus bounding box](https://www.openstreetmap.org/api/0.6/map?bbox=101.7245,3.2129,101.7362,3.2189) as `campus.osm`, then run `python3 tool/import_tarumt_map.py campus.osm assets/tarumt/campus.geojson`. If the boundary changes, update the historical map-report constraint in the database as well.

## Standalone reporter database setup

The production build defaults to the Admin/Maintenance schema. Follow the [shared integration guide](reporter-offline-integration.md) for that setup. The steps below apply to the standalone reporter schema.

Use this mode when the campus wants issued student and staff accounts and a shared report queue.

1. For a new Supabase project, apply [the base schema](../backend/schema.sql), [photo migration 001](../backend/migrations/001_report_photos.sql), [assigned location migration 002](../backend/migrations/002_reporter_assigned_locations.sql), then [campus map migration 003](../backend/migrations/003_reporter_campus_maps.sql) in the SQL Editor. For an existing project, apply the missing migrations in order before distributing this app build.
2. Create or invite users through **Authentication → Users**. Add a row in `public.reporter_profiles` for each issued user. The role comes from that table.

   ```sql
   insert into public.reporter_profiles (id, role)
   values ('AUTH_USER_UUID', 'student');
   -- Use 'staff' for a staff reporter.
   ```

3. Assign one or more campus locations to each reporter using the setup below.
4. Run the app with the project URL and **publishable** API key. In Android Studio, set the same two flags under **Run → Edit Configurations → Additional run args**.

   ```sh
   flutter run \
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
     --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY \
     --dart-define=CAMPUSCARE_LEGACY_REPORTER_SCHEMA=true
   ```

5. Sign in with an issued account. A returning reporter can restore their saved session and work with cached data while offline. Open **Synchronization** to review queued changes. [Offline integration and configuration](reporter-offline-integration.md)

Reports and updates are scoped to the signed-in reporter by database row-level security. Submission creates the pending record and its first history entry in one transaction. A repeated submission with the same ID keeps the existing report. The database restricts feedback to the owning reporter after resolution.

### Assign campus locations

The reporter module reads assignments from Supabase. An admin provisions campuses, locations and per-reporter assignments through the SQL Editor or a trusted server. Add multiple rows to assign multiple reporting locations. Remove the assignment row to revoke access to that location for future reports. Existing reports retain the location label and coordinates recorded at submission.

```mermaid
erDiagram
    AUTH_USERS ||--o| REPORTER_PROFILES : has
    REPORTER_PROFILES ||--o{ REPORTER_LOCATION_ASSIGNMENTS : receives
    REPORTER_CAMPUSES ||--o{ REPORTER_LOCATIONS : contains
    REPORTER_LOCATIONS ||--o{ REPORTER_LOCATION_ASSIGNMENTS : permits
    REPORTER_LOCATIONS o|--o{ CAMPUS_REPORTS : locates
    REPORTER_PROFILES ||--o{ CAMPUS_REPORTS : submits
    CAMPUS_REPORTS ||--o{ REPORT_UPDATES : tracks
    CAMPUS_REPORTS ||--o{ REPORT_PHOTOS : attaches
    CAMPUS_REPORTS ||--o| REPORT_FEEDBACK : receives
```

```sql
with campus as (
  insert into public.reporter_campuses (name)
  values ('TARUMT Main Campus')
  returning id
), location as (
  insert into public.reporter_locations (campus_id, block, floor, room, latitude, longitude)
  select id, 'Block D', 'Level 2', 'D201', 3.217, 101.731
  from campus
  returning id
)
insert into public.reporter_location_assignments (reporter_id, location_id)
select 'REPORTER_UUID'::uuid, id from location;
```

Use the venue's actual coordinates when provisioning a location. For existing catalog entries, insert the reporter and location IDs directly into `reporter_location_assignments`. Shared submissions use the assigned location ID, and the database supplies the label and coordinates.

### Password recovery and photos

For **Forgot password?**, configure the Supabase **Reset Password** email template to show the recovery code using `{{ .Token }}`. The reporter enters that emailed code and a new password in the app. Email delivery and password rules are managed by the Supabase project.

Photo attachments are private to the report owner and authorized operators. The photo migration stores up to three compressed images per report. The submission transaction saves the report and its photos together, and existing reports can still be read without attachments.

### Connect a campus operator workflow

The schema stores the pending queue in `public.campus_reports` and exposes `advance_campus_report` to a trusted server with the service role. Keep service credentials on the server. A campus operator can also run these examples through a privileged SQL connection:

```sql
select id, title, venue, created_at
from public.campus_reports where status = 'pending'
order by created_at;

-- Run the relevant transition for a given report.
select public.advance_campus_report('REPORT_UUID', 'inProgress', 'Assigned to maintenance');
select public.advance_campus_report('REPORT_UUID', 'invalid', 'Duplicate of an existing report');
select public.advance_campus_report('REPORT_UUID', 'resolved', 'Repair completed and verified');
```

A pending report can move to in progress or rejected. An in-progress report can move to resolved after completion is approved. Rejections require a reason. The reporter sees each transition in **Updates** and the report history. The app implements the student/staff lane. Admin and maintenance screens, their task queue, campus SSO, and OS push notifications require campus-side integration.

## Checks

```sh
flutter analyze
flutter test
```

The tests exercise campus camera bounds, the report wizard and review step, map-to-report navigation, photo persistence in demo mode, account separation, report outcomes, feedback and shared password-recovery requests.
