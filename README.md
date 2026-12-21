# CampusCare

CampusCare is a Flutter app for reporting facility issues and coordinating maintenance at TAR UMT Kuala Lumpur. Students and staff submit reports, administrators review and assign work, and maintenance teams record the outcome.

## Table of Contents

- [Introduction](#introduction)
- [Features](#features)
- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Configuration](#configuration)
- [Usage](#usage)
- [Project Structure](#project-structure)
- [API Documentation](#api-documentation)
- [Testing](#testing)
- [Troubleshooting](#troubleshooting)
- [Contributing](#contributing)
- [License](#license)

## Introduction

The app opens a shared sign-in screen and routes each account to its workspace. Supabase provides authentication, PostgreSQL data, and private report attachments. Encrypted SQLite caches data and queues supported changes on the device. Firebase Cloud Messaging delivers push notifications.

## Features

| Workspace | What you can do |
| --- | --- |
| Reporter | Create facility reports with a venue and an optional photo. Resume saved drafts, browse the campus map, and track outcomes in **My reports**. |
| Administrator | Review reports, assign maintenance tasks, review completion submissions, and manage accounts, categories, and venues. |
| Maintenance | View assigned tasks, track deadlines, submit completion details and evidence, and receive notifications and reminders on supported devices. |
| Offline support | Read cached records and save supported changes when disconnected. Inspect queued, failed, and synced work through each workspace's sync controls. |

## Prerequisites

- Git and a Flutter SDK that includes Dart `3.12.0` or later within the 3.x series, as required by [pubspec.yaml](pubspec.yaml).
- Android Studio with the Flutter and Dart plugins, Android SDK Platform 37, and a configured emulator or USB-debuggable Android device. [Flutter Android setup](https://docs.flutter.dev/platform-integration/android/setup)
- An approved CampusCare account with a matching role in the team backend.
- The Firebase Android configuration for `com.campuscare.app.campus_care_app`.

## Installation

1. Clone the repository and open the folder containing `pubspec.yaml` in Android Studio.
2. Check the Flutter toolchain and fetch the dependencies.

   ```sh
   flutter doctor
   flutter pub get
   flutter devices
   ```

3. Start the emulator or connect a device, then run the shared app entry point.

   ```sh
   flutter run
   ```

   In Android Studio, select `lib/main.dart` as the Flutter entry point and run it on the selected device.

## Configuration

### Firebase

The Android build uses `android/app/google-services.json`. If the file is missing, obtain the configuration from the team Firebase project for the Android application ID `com.campuscare.app.campus_care_app`. Use a device with Google Play services when testing push delivery. [Firebase Android setup](https://firebase.google.com/docs/android/setup)

### Supabase

The normal app uses the team project configured in [SupabaseAuthService](lib/shared/services/supabase_auth_service.dart). Use the matching project URL and publishable key. Keep service-role and secret keys on trusted servers. [Supabase API keys](https://supabase.com/docs/guides/getting-started/api-keys)

For a separate environment, point shared authentication and the reporter repository at the **same** project. Shared authentication reads its settings from [SupabaseAuthService](lib/shared/services/supabase_auth_service.dart). The [reporter initializer](lib/shared/data_management/reporter_startup.dart) reads `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` build defines and supports existing direct-table, shared RPC, and legacy reporter schemas. See the [reporter integration guide](docs/reporter-offline-integration.md#startup-and-configuration) for schema selection, profile provisioning, and SQL setup.

## Usage

1. **Report an issue.** Sign in as a student or staff member, open **New report**, choose a category and venue, and add a title, description, and optional photo. Submit the report and track it in **My reports**.
2. **Assign and review work.** Sign in as an administrator. Open **Review** to handle incoming reports and completion submissions, or use the dashboard to track reports and tasks.
3. **Complete a task.** Sign in as a maintenance user, open an assigned task, and submit completion details and evidence for review.

To check the reporter's offline behavior, first sign in online and sync the venue and category catalogs. Turn off the device's network, submit a test report, and check the queue in **Home → connection status → Synchronization**. Reconnect, use **Sync now**, and confirm the report appears once in Supabase. [Inspect local and remote data](docs/reporter-offline-integration.md#inspect-local-and-remote-data)

## Project Structure

```text
lib/
├── main.dart       Shared app entry point
├── admin/          Administration, review, and task assignment
├── maintenance/    Task handling, evidence, and reminders
├── reporter/       Report creation, history, and campus map
└── shared/         Login, push notifications, SQLite, and sync
backend/            SQL schemas, migrations, and integration tests
assets/             Campus geography, map icons, and app artwork
android/            Android build and Firebase integration
ios/                iOS platform project
test/               Flutter unit and widget tests
docs/               Setup, architecture, and test guides
```

## API Documentation

| Integration | What the app uses | Reference |
| --- | --- | --- |
| Supabase Auth | Email/password sign-in, recovery links, and session handling | [Shared auth service](lib/shared/services/supabase_auth_service.dart) |
| Supabase Data API | Reports, venues, categories, accounts, and maintenance task data | [Shared HTTP transport](lib/shared/data_management/remote_database.dart) |
| Supabase RPC | Reporter operations such as `cc_reporter_reports` and `cc_submit_report` in shared RPC mode, plus administrative and maintenance operations | [Reporter contract](backend/integration/001_shared_reporter_contract.sql) · [Maintenance task service](lib/maintenance/services/task_service.dart) |
| Supabase Storage | Private reporter photo uploads and downloads in direct-table mode | [Reporter API client](lib/reporter/services/supabase_api.dart) |
| Firebase Cloud Messaging | Device registration, push delivery, and opening a report or task from a notification | [Push service](lib/shared/services/firebase_push_notification_service.dart) |

See the [offline-first guide](docs/REUSABLE_OFFLINE_FIRST_SUPPORT.md) for the local database, queued writes, retries, and server confirmation.

## Testing

From the repository root, run the analyzer and Flutter test suite.

```sh
flutter analyze
flutter test
```

Use the [reporter test matrix](docs/REPORTER_TEST_MATRIX.md) for device checks covering offline submission, reconnect, photo caching, and account isolation. Use a staging project with test accounts for scenarios that create reports or update their status. The [SQL integration tests](backend/tests/) use a disposable database with the matching schema.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Flutter reports no devices | Start an emulator in Android Studio's **Device Manager**, or enable USB debugging and check `flutter devices`. |
| Android build cannot find SDK 37 | Install **Android SDK Platform 37** in **SDK Manager**, then rerun `flutter doctor`. |
| Gradle reports missing Firebase configuration | Confirm `android/app/google-services.json` exists and matches the app's application ID. |
| Sign-in fails or no workspace opens | Check the Auth account, the matching CampusCare profile and its role, and which Supabase project the app is configured to use. |
| A report is waiting to sync | Open **Synchronization**, check the connection, and tap **Sync now**. A rejected entry may require correcting the issue before retrying. |
| Android Studio's Database Inspector shows no tables | Use **Device Explorer** to copy the bundled SQLite database and inspect the copy. [Local database inspection](docs/reporter-offline-integration.md#inspect-local-and-remote-data) |

## Contributing

1. Branch from `main` using `feature/<short-name>` or `fix/<short-name>`.
2. Keep changes scoped to the relevant workspace or shared module, and update the corresponding docs for behavior changes.
3. Run `flutter analyze` and `flutter test`, then open a pull request into `main` with a summary and verification steps.

## Beginner documentation

- [Project overview and architecture](docs/01-project-overview.md)
- [Windows installation and configuration](docs/02-installation-guide.md)
- [Usage, testing, troubleshooting and recovery](docs/03-usage-testing-recovery.md)
