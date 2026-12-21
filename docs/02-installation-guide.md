# CampusCare_mobile_App: Windows installation and configuration

## Get the repository

Open PowerShell in a parent folder of your choice. If the repository is private, use an authorized GitHub sign-in. For an existing clone, open that folder instead.

```powershell
git clone https://github.com/MhmdMahir/CampusCare_mobile_App.git
cd CampusCare_mobile_App
git switch main
```

Use [Flutter](https://docs.flutter.dev/get-started/install) with Dart >=3.12.0 <4.0.0 and Flutter >=3.44.0 (locked SDK constraints); [Android Studio](https://developer.android.com/studio), Android SDK Platform 37, JDK 17 (CI), Git and an emulator or Android device. Flutter includes Dart; no separate Dart installation is needed. Enable Flutter/Dart IDE plugins and USB debugging if using a phone.

In PowerShell at repo root:
```powershell
flutter --version
flutter doctor -v
flutter doctor --android-licenses
flutter pub get
flutter devices
flutter run
```
Open the folder containing pubspec.yaml, not android/ alone. If flutter is unavailable add Flutter's bin directory to PATH and reopen PowerShell. Expect the shared login screen after running.

The team Supabase URL/publishable key must match the shared authentication configuration in lib/shared/services/supabase_auth_service.dart and the reporter configuration in lib/shared/data_management/reporter_startup.dart. For a separate test project follow [startup and configuration](reporter-offline-integration.md#startup-and-configuration); reporter build defines are SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY. Ensure shared authentication points to the same project too. Do not expose service-role keys. Obtain an approved account/profile with the correct role and Android Firebase configuration for com.campuscare.app.campus_care_app. The google-services.json exists in the checkout; verify it belongs to the intended project, not a personal project.

Do not blindly apply all SQL files to the team database. Select the matching integration mode with maintainers, provision test profiles and use a disposable database.

---
Source reviewed: `4208ceee7224` on `main`. Instructions checked against tracked files; installations, live services and tests were not executed for this documentation change.
