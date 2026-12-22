# Test Report — HAMQORIX Academy Management

Date: 2026-12-22
Environment: Ubuntu x86_64, Flutter 3.50.4 stable, Dart 3.14.4,
Temurin JDK 17.0.21, Android cmdline-tools 12.0.

## Automated tests — PASSED (20/20)
Command: `flutter test`
- Fee net calculation with discount/scholarship/late fee
- Fee balance / advance / status transitions
- Receipt number format and uniqueness per sequence
- Attendance percentage
- Grade boundaries, percentage, pass/fail
- Timetable conflict: overlap, back-to-back, different day, unrelated
- Password hashing verify + wrong password rejection
- Role permissions (Admin/Teacher/Accountant/Student)
- Database seed: demo academy, courses, students, phone
- Admin creation + login; wrong password rejected
- Payment transaction: unique receipts, balance updates
- Invalid payment amount rejected
- Attendance save persists
- Timetable conflict against seeded slot
- Backup export verifies; tampered backup rejected (checksum)
- Backup restore round-trip keeps data and login
- Dashboard aggregates consistent

## Static analysis
Command: `flutter analyze`
Result: no errors. Remaining items are info-level deprecation notices
(material.dart / DropdownButtonFormField value) and a few
use_build_context_synchronously infos in guarded flows.

## APK build — BLOCKED, needs approval
The Android SDK platform/build-tools installation via `sdkmanager`
(platform-tools, platforms;android-36, build-tools;36.0.0) was started
but its approval card timed out and the process was terminated before
installing. Per instructions it was not retried without approval.
Once approved, run:

```bash
export JAVA_HOME=$HOME/workspace/toolchains/jdk
export ANDROID_HOME=$HOME/workspace/toolchains/android-sdk
export PATH=$HOME/workspace/toolchains/flutter/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$JAVA_HOME/bin:$PATH
yes | sdkmanager --licenses
sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.0.0"
cd ~/workspace/hamqorix_academy_app
flutter build apk --release
flutter build apk --debug
```

## Emulator / device testing — NOT DONE
No /dev/kvm in this environment, so no Android emulator was run.
No physical device was connected. On-device checks still needed after
APK build: install, first-run admin setup, student registration, fee
payment + receipt print, attendance, reports, backup/restore, offline use.
