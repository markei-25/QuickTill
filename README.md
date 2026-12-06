# QuickTill

Offline-first POS and inventory kiosk for market stalls. Built with Flutter, Dart, and SQLite for Android, Windows, macOS, Linux, and mobile form factors.

## Run

1. Install Flutter 3.50 or newer.
2. From this directory, run `flutter pub get`.
3. Run `flutter run -d windows` for Windows or `flutter run` for a connected device.

## Default accounts

- Employee: PIN `1111`
- Administrator: PIN `1234`

The app creates `quicktill.db` in the QuickTill application documents folder on first launch and seeds a sample stall menu.
