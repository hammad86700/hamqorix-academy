# Academy Management — HAMQORIX Software House

**Turning Ideas Into Software.**

A complete, offline-first Android academy management app built with Flutter.
It works on one Android phone without internet: students, admissions,
courses, batches, teachers/staff, attendance, fees with receipts, exams and
results, timetable, ID cards, notifications, reports, users/roles, settings
and backup/restore. All data is stored locally in SQLite on the phone.

Demo configuration uses public information about National Freelancing &
E-Commerce Academy (NFE Academy), Rahim Yar Khan, only as editable demo
data. This is **not** an official endorsement or partnership. All demo
students, teachers and payments are fictional. See `SOURCES.md`.

## Install on Android
1. Copy `hamqorix-academy-release.apk` to your phone.
2. Tap the APK and allow "Install unknown apps" for your file manager if
   Android asks.
3. Open **Academy Management**.
4. First run: create your Academy Admin account (your own username and
   password — there is no default password).
5. Explore the demo data, then clear it in **Settings & Backup → Clear
   Demo Data**, and edit the academy profile in Settings.

## Build from source
Requirements: Flutter stable, JDK 17, Android SDK.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
# APK: build/app/outputs/flutter-apk/app-release.apk
```

The release APK in this delivery is signed with the debug key so it can be
installed directly. For Google Play, create your own upload keystore and
configure signing in `android/app/build.gradle.kts` (see LIMITATIONS.md).
Never share your keystore or its passwords.

## Project structure
- `lib/main.dart` — app, theme, GoRouter navigation, setup/login, shell
- `lib/config.dart` — module + entity/field definitions (config-driven CRUD)
- `lib/screens.dart` — dashboard, generic CRUD list/form/detail
- `lib/special_screens.dart` — attendance, fees, marks, ID cards, reports,
  users, settings/backup
- `lib/db.dart` — SQLite schema, migrations, seed, transactions, backup
- `lib/logic.dart` — pure business logic (fees, grades, conflicts, hashing)
- `lib/pdf_service.dart` — receipt/ID/result/admission/report PDFs
- `test/` — unit + database tests

State management: Riverpod. Navigation: GoRouter. Database: SQLite via
sqflite (see LIMITATIONS.md for why Drift was not used).

## Data safety
- Export a backup regularly from **Settings & Backup** and keep it safe
  (it contains academy records).
- Passwords are stored only as salted hashes.
- Archive students instead of deleting them to protect fee history.

Powered by HAMQORIX.
