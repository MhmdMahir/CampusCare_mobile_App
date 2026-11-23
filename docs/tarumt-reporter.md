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
4. Select the device and click **Run** with `lib/main.dart` as the Flutter entry point. To run from the project terminal, use `flutter devices` followed by `flutter run`.

## Reporter workflow

The default build opens in demo mode. Choose **Continue as demo student** or **Continue as demo staff**. Each role has its own reports and feedback saved on the device. Demo reports include pending, in-progress, rejected and resolved examples. New demo submissions stay pending.

- On **Map**, pan or zoom around campus, search for a named venue, or tap an unlabelled campus location. **Fit entire campus** shows the full boundary. **New report** opens the form, and **Report here** carries the selected position into it.
- Choose a category and a named venue, or drop a pin and enter a location name. Add a title and details, then submit. The report starts **Pending** and appears in **My reports**, **Updates** and as a blue pin on the map. Pins at the same coordinates show their report count.
- Tap a report from its pin, **My reports** or **Updates** to view its details and status history. **Show on campus map** reopens the map at its location.
- An approved report moves to **In progress**. A rejected report shows the reason. A resolved report shows the completion update and offers a one-time, optional satisfaction rating and comment.
- **Updates** is the in-app inbox. In shared mode the dashboard checks for updates every 30 seconds while active. Use **Refresh reports** or pull to refresh for an immediate check. Use **Refresh report** inside a report’s details.

## Campus map

The map uses real latitude and longitude with `flutter_map`. The bundled vector snapshot includes mapped roads, walking paths, building footprints, sports facilities and 81 named locations. This keeps the map available offline without an API key. The camera centre stays inside the campus polygon, and the map masks surrounding areas outside it. Report pin placement uses the same boundary, with an additional database check in shared mode.

The boundary follows [OpenStreetMap way 421754739](https://www.openstreetmap.org/way/421754739), the mapped TAR UMT Kuala Lumpur campus. Detail and boundaries follow the available OpenStreetMap coverage at the time of the snapshot. Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL](https://opendatacommons.org/licenses/odbl/1-0/).

To refresh the snapshot, fetch [the campus bounding box](https://www.openstreetmap.org/api/0.6/map?bbox=101.7245,3.2129,101.7362,3.2189) as `campus.osm`, then run `python3 tool/import_tarumt_map.py campus.osm assets/tarumt/campus.geojson`. If the boundary changes, update the polygon constraint in the deployed database as well.

## Shared reporting setup

Use this mode when the campus wants issued student and staff accounts and a shared report queue.

1. Create a Supabase project and apply [the schema](../backend/schema.sql) once in its SQL Editor.
2. Create or invite users through **Authentication → Users**. Add a row in `public.reporter_profiles` for each issued user. The role comes from that table.

   ```sql
   insert into public.reporter_profiles (id, role)
   values ('AUTH_USER_UUID', 'student');
   -- Use 'staff' for a staff reporter.
   ```

3. Run the app with the project URL and **publishable** API key. In Android Studio, set the same two flags under **Run → Edit Configurations → Additional run args**.

   ```sh
   flutter run \
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
     --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
   ```

4. Sign in with an issued account. Sign-in lasts for the active app session. If the token expires, sign out and sign in again.

Reports and updates are scoped to the signed-in reporter by database row-level security. Submission creates the pending record and its first history entry in one transaction. A repeated submission with the same ID keeps the existing report. The database restricts feedback to the owning reporter after resolution.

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

The tests exercise camera bounds, venue-to-form submission, the issue pin opening the submitted report, persistence across repo instances, demo account separation and feedback eligibility.
