# Reporter and offline sync test matrix

Run `flutter pub get` and `flutter run`. The launcher uses the team's Supabase project by default. Use a staging project with matching schema and policies for cases that create reports, change status, revoke access, or test password recovery. Pass its URL and public key using `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` build defines. Use two approved test Reporter accounts, a venue with coordinates, and a JPG or PNG under 1 MB. Give each submitted report a unique test title.

| ID | Area | What to test | Expected result |
| --- | --- | --- | --- |
| DB-01 | Fresh SQLite startup | Launch on a fresh app install with the device offline. | The launcher creates SQLite and opens sign-in. First sign-in requires a connection. |
| DB-02 | Existing installation | Queue a report on the previous build. Install the new build over it using the same app ID, project, and browser origin if applicable. Reopen while offline. | The saved account, draft, cached photos, and pending report remain available. |
| AUTH-01 | Sign-in and session restore | Sign in online. Sync once, switch off connectivity, and restart the app. | The account returns with its cached reports, categories, and venues. |
| AUTH-02 | Account isolation | Sign out as account A. Sign in as account B and open reports, the sync queue, and the map. | Account B sees only its own reports and queued changes. |
| AUTH-03 | Registration and recovery | On staging, register with an approved campus email. Follow the confirmation and recovery flows allowed by project settings. | Auth accepts the configured flows and an approved profile can sign in. |
| REP-01 | Form validation | Open **New report**. Try advancing with blank text, no category, or no venue. Complete all required fields. | The form identifies missing input and allows a valid report to proceed. |
| REP-02 | Draft recovery | Enter report details and leave the form before submitting. Reopen **New report** after restarting. | The draft reappears with the saved inputs. |
| REP-03 | Online submission | Submit a report with a unique title and one valid photo. Open **My reports**, then open the report detail. | The report appears in history, sync confirms it once, and the online attachment is viewable. |
| REP-04 | Search and status | Find a report by title or reference. Have a staging admin update its status, then run **Sync now** and apply a status filter. | Search finds the report, the updated status arrives from the server, and the filter matches it. |
| REP-05 | Resolved feedback | Open a resolved report. Test rating and one submission on a project with the Reporter RPC contract. | One permitted entry is accepted. The team project's direct-table mode keeps feedback unavailable. |
| MAP-01 | Campus map | Open **Campus Issue Map**, search for a venue with coordinates, tap its marker, and open the reports for that venue. | The expected venue and authorized reports are shown. |
| MAP-02 | Report from a map location | Select a venue marker and tap **New report** from its details. Review the location before submitting. | The selected venue carries into the report form and remains subject to the project's location rules. |
| OFS-01 | Offline submission | Sync online first, then go offline. Submit a new report with a unique title and restart offline. | The report appears in **My reports** and remains queued across the restart. |
| OFS-02 | Reconnect and deduplication | Restore connectivity, use **Sync now** during the automatic sync, and inspect the test report in Supabase by its ID. | The queue entry clears after confirmation. Supabase contains one row for that report ID. |
| OFS-03 | Manual sync while offline | Tap the connection banner on **Home** and choose **Sync now** while offline. | The sheet explains that changes are saved locally and the queue remains intact. |
| OFS-04 | Rejection and recovery | In staging, submit a queued report that the server permanently rejects. Review it in **Synchronization**, then exercise **Retry** or **Discard**. | The error appears on the queued item. Retry requeues it and discard requires confirmation. |
| OFS-05 | Offline photo cache | While online, open a synced report's photo to cache it. Go offline and reopen that report detail. | The cached photo is viewable. An attachment that has never been downloaded may need a connection. |

Record the build, device, project mode, and outcome for each case. The Flutter suite covers startup and SQLite, Reporter flows, maps, and failure and replay scenarios using local files and mocked server responses. The table above is for device and staging checks with actual test accounts.

```sh
flutter analyze
flutter test --reporter expanded
```
