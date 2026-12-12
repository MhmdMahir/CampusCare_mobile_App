# campus_care_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
# CampusCare_mobile_App

## TAR UMT KL Campus reporting

See the [campus map and reporter guide](docs/tarumt-reporter.md) for the feature-branch setup, Android Studio steps, reporting workflow and shared database setup.

Start with the [development setup guide](docs/reporter-offline-integration.md#start-here). It shows how to run with a Supabase account and [compare SQLite with Supabase](docs/reporter-offline-integration.md#inspect-local-and-remote-data).

## Onboarding: just cloned the repo?

### 1. Install prerequisites

| Tool | Version | Check |
|------|---------|-------|
| Flutter SDK | stable, Dart `^3.12.0` (we use Flutter 3.47.x) | `flutter --version` |
| Android Studio (Android SDK + emulator) | latest | `flutter doctor` |
| Xcode + CocoaPods (macOS only, for iOS) | latest | `flutter doctor` |

Install Flutter: https://docs.flutter.dev/get-started/install

### 2. Verify your setup

```sh
flutter doctor
```

Fix every red ✗ for the platform you'll run on. Android-only devs can ignore the Xcode items.

### 3. Get dependencies

```sh
cd CampusCare_mobile_App
flutter pub get
```

### 4. Run the app

Start an emulator or connect a device. The app uses the team Supabase project by default. Sign in with an approved Reporter account.

```sh
flutter devices   # confirm a device is listed
flutter run
```

To launch the offline-first entry point directly, use `flutter run -t lib/shared/data_management/main.dart`. Both entry points create or upgrade the same SQLite database at startup. [Reporter and offline sync test matrix](docs/REPORTER_TEST_MATRIX.md)

Hot reload: press `r` in the terminal. Hot restart: `R`. Quit: `q`.

### 5. Check before you push

```sh
flutter analyze
flutter test
```

Both must pass.

## Project layout

```
lib/        app source (entry point: lib/main.dart)
test/       widget and unit tests
android/    Android platform project
ios/        iOS platform project
pubspec.yaml  dependencies and assets
```

## Git workflow

1. `git pull origin main`
2. `git checkout -b feature/<short-name>`
3. Commit, push, open a pull request into `main`.

Don't push straight to `main`.

## Common problems

| Symptom | Fix |
|---------|-----|
| `pub get` fails / weird package errors | `flutter clean && flutter pub get` |
| iOS build fails on pods | `cd ios && pod install --repo-update` |
| "No devices found" | Start an emulator in Android Studio (Device Manager) or `open -a Simulator` |
| Android licenses warning | `flutter doctor --android-licenses` |
