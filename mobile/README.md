# VisionMate mobile (Flutter)
Run: `flutter pub get && flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000` (Android emulator -> local Django).
APK: `flutter build apk --dart-define=API_BASE_URL=https://YOUR-BACKEND`.
Test: `flutter analyze && flutter test`. Screenshots: `flutter test --update-goldens test/goldens_test.dart`.
Voice question: mic button in the question field (ar_EG dictation, needs device speech service).
