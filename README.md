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

See the [reporter offline integration guide](docs/reporter-offline-integration.md) for configuration, account setup, database operations, sync, and verification.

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

Start an emulator/simulator or plug in a device, then:

```sh
flutter devices   # confirm a device is listed
flutter run --dart-define=CAMPUSCARE_DEMO=true
```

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
