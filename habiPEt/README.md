# habiPEt (Flutter Application)

Flutter implementation of **habiPEt**, a gamified habit-tracking mobile app built for **MTM4186 Mobile Programming Final Project — Team 29 (Şüheda Mazlum)**.

For course deliverables, Figma links, Milestone PDFs, and final submission notes, see the repository root [`README.md`](../README.md). For architecture and coding standards, see [`project.md`](project.md).

---

## Environment & Versions

- **Flutter SDK:** `3.47.8` (stable channel)
- **Dart SDK:** `3.13.7` (`pubspec.yaml` constraint: `^3.13.5`)
- **App Version:** `1.0.0+1`
- **Android Build Configuration:**
  - `applicationId` / `namespace`: `com.habipet.habipet`
  - `compileSdk`: `37` (required by `flutter_local_notifications` / `androidx.core:core:1.19.0`)
  - `minSdk` / `targetSdk`: inherited from Flutter defaults (`flutter.minSdkVersion` / `flutter.targetSdkVersion`)
  - Java / Kotlin target: `Java 17` with `isCoreLibraryDesugaringEnabled = true` (`com.android.tools:desugar_jdk_libs:2.1.4`)
  - Android Gradle Plugin: `9.1.0` | Kotlin: `2.4.0` | Google Services plugin: `4.4.4`
  - Android permissions: `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE`
- **Key Dependencies (`pubspec.yaml`):**
  - `firebase_core: ^5.3.0`
  - `firebase_auth: ^7.2.0`
  - `cloud_firestore: ^7.3.0`
  - `flutter_local_notifications: ^23.2.0`
  - `timezone: ^0.11.2`
  - `flutter_timezone: ^5.1.1`
  - `cupertino_icons: ^1.0.8`

---

## Setup & Commands

Run all commands inside the `habiPEt/` directory:

```bash
cd habiPEt

# 1. Install dependencies
flutter pub get

# 2. Static analysis (must pass with 0 issues)
flutter analyze

# 3. Unit and widget tests
flutter test

# 4. Run on a connected Android emulator/device
flutter run

# 5. Build debug APK (outputs build/app/outputs/flutter-apk/app-debug.apk)
flutter build apk --debug
```

### Installing the Debug APK (`habiPEt_Android_Debug.apk`)
> **Note:** The packaged APK (`habiPEt_Android_Debug.apk`) is a **debug build** (debug-signed, not a release/Play Store build), intended for evaluation and emulator/device testing.

- **On an Android emulator or USB-debugging device:**
  ```bash
  adb install -r habiPEt_Android_Debug.apk
  ```
- **Directly on an Android device:** Copy `habiPEt_Android_Debug.apk` to the device, tap it in the Files app, enable **Install unknown apps** when prompted, launch **habipet**, and grant notification permissions for scheduled reminders.
- **Notes:** Requires internet access for Firebase Auth and Cloud Firestore. If a build with a different signature exists, uninstall it first. Not tested on a physical Android device or as a release-signed APK.

### Firebase Configuration
- The repository is configured for Firebase project `habipet-eac6e` on **Android** (`android/app/google-services.json`) and **Web** (`lib/firebase_options.dart`).
- If you connect your own Firebase project, regenerate configs with `flutterfire configure`, enable **Email/Password** and **Anonymous** sign-in providers in Firebase Authentication, create the Cloud Firestore database, and publish [`firestore.rules`](firestore.rules) under **Firestore Database → Rules**.
- Never commit private Admin SDK credentials, service account JSON files, or personal test data.

---

## Architecture & Firebase Overview

- **Feature-oriented MVC/Repository pattern** using Flutter's built-in `ChangeNotifier`, `ListenableBuilder`, and `InheritedWidget` (`AppScope`) — no heavy third-party state management packages.
- **Session & Data Orchestration:** `AuthGate` listens to `AuthController` and `UserDataSyncController` to route between loading, `LoginView`, sync error retry, and `AppBottomNavigation`.
- **Cloud Firestore Schema:**
  - `users/{uid}` — profile info, `joinedDate`, `coins`, `pet` state, settings, `selectedHabitId`
  - `users/{uid}/habits/{habitId}` — habit details, independent streaks, completion history, reminder time
  - `users/{uid}/badges/{badgeId}` — unlock status, progress days, category
  - `users/{uid}/cupboard/{foodId}` — food inventory and quantity
  - `users/{uid}/purchases/{purchaseId}` — atomic Market purchase receipts (`update` disabled)
- **Atomic Operations:** `purchaseFoodAtomic` and `feedPetAtomic` in [`lib/core/services/user_data_repository.dart`](lib/core/services/user_data_repository.dart) use Firestore transactions (`runTransaction`) with authoritative catalog pricing.
- **Local Notifications:** [`lib/core/services/local_notification_service.dart`](lib/core/services/local_notification_service.dart) uses `FlutterLocalNotificationService` on Android/iOS and `NoOpLocalNotificationService` on Web.
- **Security Rules:** [`firestore.rules`](firestore.rules) enforces owner-only access (`request.auth.uid == userId`), validates non-negative integer fields and pet bounds, disallows updates to `purchases`, permits owner `delete` on `users/{userId}` and all subcollections, and denies all other paths.

---

## Core Features

- Real Firebase Auth: sign-up (name, surname, email, password confirm, optional gender/birth date, required KVKK acceptance), sign-in, guest login, guest upgrade preserving UID/progress, Remember Me (email only), Forgot Password, email verification/resend, password change, and secure account deletion.
- Virtual pet care: selectable pet species, customizable name/species while preserving level/XP/age/satiety, feeding animations, Day-1 start for new users.
- Independent habits & Calendar: custom colors/icons, per-habit streaks and 21-day goals, habit-specific reminder times, completion/delete notification sync, Apple-style Calendar overview.
- Badges (**Rozet**) & Currency (**Jeton**): multi-habit, daily, weekly, monthly, yearly, and 21-day special badges awarding spendable **Jeton** for Market food purchases.
- Sage & Cream Material 3 light/dark themes with persistent theme selection, circular adaptive Android launcher icons, and clamped scroll physics (no stretch overscroll).

---

## Verification Status

| Check | Status | Details |
| --- | --- | --- |
| `flutter analyze` | **PASS** | `No issues found!` |
| `flutter test` | **PASS** | `28/28` tests passed across `auth_test.dart`, `firestore_features_test.dart`, `notifications_and_account_test.dart`, and `widget_test.dart` |
| `flutter build apk --debug` | **PASS** | Built `build/app/outputs/flutter-apk/app-debug.apk` |
| Android emulator QA (`Medium_Phone_API_37.0`, API 37) | **PASS** | Verified registration, Day-1 fresh start, profile edit, habits, real notification delivery, atomic Market purchase, persistence across force-stop, account isolation, `Rozet`/`Jeton` wording, and secure deletion of two temporary QA accounts (after publishing `firestore.rules`) |
| `logcat` / overflow check | **PASS** | Zero Flutter `FATAL`, `RenderFlex`, or `PERMISSION_DENIED` errors after publishing rules |

### Untested / Unconfigured Platforms
- **iOS:** Not configured in `firebase_options.dart`; not built or tested (no macOS/Xcode environment).
- **macOS / Windows / Linux:** Not configured in `firebase_options.dart`; not tested.
- **Physical Android device:** Not tested (verified on Android emulator only).
- **Web (final regression):** Firebase Web is configured and verified during earlier Auth/Firestore checks; scheduled local notifications are Android/iOS only. Final APK/notification acceptance suite ran on Android emulator.
- **Release signing / store build:** Not tested (debug signing only).
