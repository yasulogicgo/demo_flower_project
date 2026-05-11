@echo off
REM Run the Windows dev flavor of this Flutter app using the dev entrypoint.
cd /d "%~dp0"
flutter run -d windows --flavor dev -t lib/main_dev.dart
pause
