# Limitations and honest notes

- **Single-device first:** The app is complete on one phone, offline.
  Multi-phone sharing over local Wi-Fi and cloud sync are NOT included in
  this version. A future host/server sync would need device pairing,
  secure transport, change tracking and conflict resolution. Do not try to
  share the SQLite file between phones.
- **Database library:** The brief preferred Drift. sqflite is used instead
  for build reliability (no code-generation step), with the same relational
  schema, foreign keys, indexes, migrations and transactions.
- **Printing:** Receipts, ID cards, result cards, admission forms and
  reports are generated as PDFs and printed/shared through the Android
  system print service, which supports Wi-Fi printers and Bluetooth
  printers registered with Android. Direct Bluetooth thermal (ESC/POS)
  printing inside the app is not implemented.
- **Notifications:** Announcements and fee reminders are in-app
  notifications (a fee reminder is created on admin/accountant login when
  dues are pending). OS push notifications are not included because the
  app is offline-first with no server.
- **Photos:** Student photos are picked from the gallery and the file path
  is stored. If the original photo is deleted from the phone, the avatar
  falls back to initials. Photos are not embedded in backups.
- **Backup:** Backup is a checksummed JSON export of all tables. It
  includes user password hashes (not plain passwords), so keep backup
  files private. Restore replaces all current data after confirmation.
- **Signing:** The delivered release APK is debug-signed for direct
  installation. For Google Play, sign with your own upload keystore.
- **Security model:** Role permissions control which modules each user can
  open on this device. Anyone with the unlocked phone and an admin login
  has full access — use a strong phone lock and admin password.
- **Emulator testing:** See TEST_REPORT.md for what was actually tested.
