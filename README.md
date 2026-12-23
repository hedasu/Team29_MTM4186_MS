# habiPEt — Gamified Habit Tracker

**Course:** MTM4186 Mobile Programming Final Project  
**Team:** Team 29  
**Author:** Şüheda Mazlum  
**GitHub Repository:** https://github.com/hedasu/Team29_MTM4186_MS

## Project Overview
**habiPEt** is a gamified habit-tracking mobile application built with **Flutter** and **Firebase**. Users create and track independent habits, build streaks, earn achievement badges (**Rozet**), receive spendable coins (**Jeton**) from badges, buy food in the Market, and feed their virtual pet to earn XP and level up. Pet age reflects the user's real account start date (starting at Day 1 for new accounts), and level progression is tied to feeding.

---

## Final Project Phase (Current Implementation)

The full Flutter application lives in [`habiPEt/`](habiPEt/) and extends the Milestone design into a working Firebase-backed app.

### Key Implemented Features
- **Firebase Authentication & Guest Flow:** Email/password sign-up and sign-in, anonymous guest login (`signInAnonymously`), guest-to-permanent upgrade (`linkWithCredential` preserving UID and progress), password reset email, email verification & resend, in-app password change, Remember Me (email-only local persistence; passwords are never stored locally or in Firestore), and Turkish validation/error messages.
- **Cloud Firestore Persistence:** User-scoped persistence under `users/{uid}` with `habits`, `badges`, `cupboard`, and `purchases` subcollections. New accounts start fresh at Day 1 with `0` coins, empty habits/cupboard, level 1 pet (`0` XP), and locked badges. Existing accounts retain progress.
- **Atomic Market & Feeding Transactions:** Market purchases and pet feeding execute inside Firestore `runTransaction` calls using authoritative catalog prices and purchase receipts.
- **Consistent Economy Terminology:** Achievement awards are labeled **Rozet**, and spendable currency is labeled **Jeton** across Market, Cupboard, Badges, Calendar, Profile, Help & Support, and error messages (Firestore schema fields such as `coins` and `rewardCoins` remain unchanged).
- **Local Notifications (Android):** Real scheduled notifications via `flutter_local_notifications` with habit-specific times, daily reminders, pet feeding reminders, device timezone support, permission handling, automatic cancellation on habit delete/completion (pushed to next day) and sign-out/account switch. Web gracefully falls back to `NoOpLocalNotificationService`.
- **Profile, Legal Drafts & Secure Account Deletion:** Editable profile fields (name, surname, optional gender and birth date), academic project drafts for KVKK Aydınlatma Metni and Gizlilik Politikası, and a reauthenticated **Hesabı Kapat & Sıfırla** flow that deletes Firestore user data, cancels notifications, deletes the Firebase Auth account, and returns cleanly to `LoginView`.
- **UI & Polish:** Sage & Cream Material 3 light/dark themes with persistent theme storage, circular adaptive Android launcher icons, and disabled Android stretch overscroll (`ClampingScrollPhysics`).

### Firebase Architecture & Security Rules
- **Firebase Project:** `habipet-eac6e` (configured for **Android** and **Web** in [`habiPEt/lib/firebase_options.dart`](habiPEt/lib/firebase_options.dart))
- **Firestore Security Rules:** [`habiPEt/firestore.rules`](habiPEt/firestore.rules)
  - Strict owner isolation (`request.auth != null && request.auth.uid == userId`)
  - Non-negative integer and valid pet state validation
  - Immutable `purchases` records (`allow update: if false;`)
  - Owner `delete` permitted on `users/{userId}` and subcollections (`habits`, `badges`, `cupboard`, `purchases`) to support secure account deletion
  - Default deny on all unmatched paths
- **Detailed Technical Documentation:** See [`habiPEt/README.md`](habiPEt/README.md) and [`habiPEt/project.md`](habiPEt/project.md).

### Final Deliverables
- **Source Code:** [`habiPEt/`](habiPEt/)
- **Final Report (PDF):** [`docs/habiPEt_Final_Report_Team29.pdf`](docs/habiPEt_Final_Report_Team29.pdf)
- **Project Presentation Video (V2, MP4):** [`docs/habiPEt_Final_Presentation_v2.mp4`](docs/habiPEt_Final_Presentation_v2.mp4)
- **English Subtitles (V2, SRT):** [`docs/habiPEt_English_Subtitles_v2.srt`](docs/habiPEt_English_Subtitles_v2.srt)
- **Android Debug APK (`v1.0.0`):** [`habiPEt_Android_Debug.apk` (GitHub Release v1.0.0)](https://github.com/hedasu/Team29_MTM4186_MS/releases/tag/v1.0.0) *(debug-signed build — not committed directly to Git; see installation instructions below)*
- **Submission Checklist:** [`SUBMISSION_CHECKLIST.txt`](SUBMISSION_CHECKLIST.txt)

### Android APK Installation (`habiPEt_Android_Debug.apk`)
> **Important:** `habiPEt_Android_Debug.apk` is a **debug-signed build** generated with `flutter build apk --debug` for course evaluation and testing. It is **not** a Play Store release-signed APK.

- **Option 1 — Direct installation on an Android phone/tablet:**
  1. Transfer `habiPEt_Android_Debug.apk` to the Android device.
  2. Open the file from the Files app (if prompted, allow **Install unknown apps** for that file manager/browser).
  3. Complete installation, open **habipet**, and allow notification permission if you want scheduled habit/pet reminders.
- **Option 2 — Installation via ADB (emulator or USB-debugging device):**
  ```bash
  adb install -r habiPEt_Android_Debug.apk
  ```
- **Requirements:** Active internet connection for Firebase Authentication and Cloud Firestore. If an older build with a different signing key is installed, uninstall it first. Physical Android devices were not tested; QA was performed on the `Medium_Phone_API_37.0` (API 37) emulator.

### Verification Summary
- `flutter analyze`: **0 issues**
- `flutter test`: **28/28 passed** (`auth_test.dart`, `firestore_features_test.dart`, `notifications_and_account_test.dart`, `widget_test.dart`)
- `flutter build apk --debug`: **Succeeded**
- **Android Emulator QA (`Medium_Phone_API_37.0`, API 37):** Verified registration, Day-1 start, profile editing, habits, real notification delivery, atomic Market purchase, persistence across force-stop, two-account data isolation, `Rozet`/`Jeton` terminology, clean `logcat`, and live end-to-end deletion of two temporary QA accounts (including subcollections, alarm cancellation, return to `LoginView`, and rejected re-login) after publishing updated `firestore.rules`.
- **Untested / Unconfigured Platforms:**
  - **iOS:** Not configured in `firebase_options.dart`; not built or tested (no macOS/Xcode environment).
  - **Desktop (macOS, Windows, Linux):** Not configured in `firebase_options.dart`; not tested.
  - **Physical Android Device:** Not tested (verified on Android emulator only).
  - **Web (final regression):** Firebase Web is configured and was used during initial Auth/Firestore verification; scheduled local notifications are Android/iOS only (`NoOpLocalNotificationService` on Web). Final APK/notification acceptance tests ran on Android emulator.
  - **Release Build:** Not built or signed with a release keystore (`debug` signing only).

---

## Milestone Phase (Preserved Design & Architecture Deliverables)

The original MTM4186 individual milestone deliverables and Figma links are preserved unchanged below:

### Figma — Instructor View Access
- **Entire editable design file (wireframes and mockups):** https://www.figma.com/design/Jz6ld8DTmhEavyI7OhdevI
- **Wireframes (start at Welcome):** https://www.figma.com/design/Jz6ld8DTmhEavyI7OhdevI?node-id=2-222
- **Mockups (start at Welcome):** https://www.figma.com/design/Jz6ld8DTmhEavyI7OhdevI?node-id=2-2
- **Prototype starting screen:** https://www.figma.com/design/Jz6ld8DTmhEavyI7OhdevI?node-id=2-2

The Figma file contains fourteen editable mobile screens (seven wireframes and seven mockups). Core screen navigation is connected in Figma. A supplemental HTML interaction demo is preserved at [`assets/prototype-demo.html`](assets/prototype-demo.html) (not a replacement for the Figma prototype).

### Milestone Required Deliverables
1. Design justification: [`docs/design-justification.pdf`](docs/design-justification.pdf)
2. User flow diagram: [`docs/user-flow.pdf`](docs/user-flow.pdf)
3. Figma wireframes: linked above; SVG source copies in [`assets/wireframes/`](assets/wireframes/)
4. Figma mockups: linked above; SVG source copies in [`assets/mockups/`](assets/mockups/)
5. Figma interactive prototype: linked above (test in Figma Present mode)
6. Architecture and protocols: [`docs/architecture-and-protocols.pdf`](docs/architecture-and-protocols.pdf)

> During the Milestone phase, persistence was initially planned as local-first; in the Final phase above, this evolved into a full Firebase Authentication + Cloud Firestore architecture with owner-scoped security rules.

---

## Final Report & Project Video
- **Final Report:** [`docs/habiPEt_Final_Report_Team29.pdf`](docs/habiPEt_Final_Report_Team29.pdf)
- **Project Video (V2):** [`docs/habiPEt_Final_Presentation_v2.mp4`](docs/habiPEt_Final_Presentation_v2.mp4)
- **English Subtitles (V2):** [`docs/habiPEt_English_Subtitles_v2.srt`](docs/habiPEt_English_Subtitles_v2.srt)
- **Android Debug APK (`v1.0.0`):** Published on **GitHub Releases** — [`v1.0.0`](https://github.com/hedasu/Team29_MTM4186_MS/releases/tag/v1.0.0) (`habiPEt_Android_Debug.apk`, debug-signed build; not stored in the Git tree due to size).

## Submission Notes
Before final submission, verify the remaining items in [`SUBMISSION_CHECKLIST.txt`](SUBMISSION_CHECKLIST.txt) (Figma permissions/prototype, Google Sheet links, Firebase Console check) and submit the package following the course's naming and upload instructions on `online.yildiz.edu.tr`.
