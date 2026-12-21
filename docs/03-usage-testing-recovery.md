# CampusCare_mobile_App: Usage, testing, troubleshooting and recovery

## End-to-end checklist
1. Reporter signs in online and syncs categories/venues, selects New report, enters title/description, venue and optional photo; check My reports and campus map.
2. Admin opens Review, assigns a test task and reviews completion.
3. Maintenance signs in, views assigned task, submits evidence.
4. Reporter goes offline after initial sync, submits a synthetic report, opens Synchronization; reconnect, Sync now and verify exactly one remote report. Verify separate test accounts cannot see unauthorized records.

```powershell
flutter analyze
flutter test
flutter build apk --release
```
CI uses JDK 17 and stable Flutter, producing build/app/outputs/flutter-apk/app-release.apk; run SQL tests in a matching disposable database per [reporter test matrix](REPORTER_TEST_MATRIX.md). Check Android push on a Google Play-services device. iOS builds require macOS/Xcode.

| Symptom | Action |
|---|---|
| No devices | Start emulator; flutter devices |
| SDK 37 missing | Android Studio SDK Manager |
| Missing Firebase configuration | Check Android app ID and approved config |
| No workspace on login | Verify profile role and same Supabase endpoint |
| Pending sync | Reconnect; inspect failed queue and retry once corrected |

Before reinstalling or wiping a device, sync pending work, check remote confirmation and preserve authorized attachments/drafts according to team policies. Never copy another user's encrypted database or credentials. Preserve team project configuration, migrations and signing keys through authorized storage; Git alone is not a database backup. Test builds using a staging backend; release APK signing and production access require team approval.

---
Source reviewed: `4208ceee7224` on `main`. Instructions checked against tracked files; installations, live services and tests were not executed for this documentation change.
