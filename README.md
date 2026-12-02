# VisionMate

Assistive app for blind and low-vision users: take or pick a photo, get a spoken description (Egyptian Arabic or English) and ask questions about it.

**Version:** matches the APK with sha256 starting `a333c427` (voice-fix build, 1 Dec 2026, 10:31 PM Cairo).

- `backend.zip`: Django REST API (SQLite, JWT auth, Gemini vision + Gemini TTS, free tier).
- `mobile.zip`: Flutter app (Android).

No secrets are stored here. The backend reads its keys from a `.env` file you create (see `backend/.env.example`).

## Run the backend
```
cd backend
python3 -m venv venv && . venv/bin/activate
pip install -r requirements.txt
cp .env.example .env          # set DJANGO_SECRET_KEY and GEMINI_API_KEY (free: https://aistudio.google.com/apikey)
python manage.py migrate
python manage.py runserver 0.0.0.0:8000
pytest
```
Endpoints: `/api/health/`, `/api/auth/*`, `/api/vision/analyze/`, `/api/vision/speak/`, `/api/vision/history/`.

## Run the app
```
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<your-backend-host>:8000
flutter test
flutter build apk --release --dart-define=API_BASE_URL=https://<your-backend-host>
```
Descriptions are spoken with the server's Gemini voice. If it is unavailable (quota, no internet, playback problem) the app falls back to the phone's voice and shows a small note saying so.

Spoken descriptions are assistive guidance, not a guarantee of safe navigation.

## Download
The Android APK is on the [Releases](https://github.com/ahmedmohamed33313/visionmate-source/releases) page.

## Screenshots
These are renders of the app's real screens, produced by the Flutter widget tests (`mobile/test/goldens/`) with sample data. They are not photos from a physical phone.

| Home | Description result |
|---|---|
| <img src="mobile/test/goldens/04_home.png" width="240"> | <img src="mobile/test/goldens/06_assist_result.png" width="240"> |
| **History** | **Settings** |
| <img src="mobile/test/goldens/08_history.png" width="240"> | <img src="mobile/test/goldens/10_settings.png" width="240"> |

## Features
- Photo to spoken description in Egyptian Arabic or English
- Ask follow-up questions about the photo (typed or by voice)
- JWT login, per-user history, settings (language, speech rate, high contrast) and an emergency contact
- Server voice (Gemini TTS) with automatic fallback to the phone's voice
- Backend tests with pytest, app tests with flutter test

## Project layout
- `backend/` Django REST API, see `backend/README.md`
- `mobile/` Flutter Android app, see `mobile/README.md`

## License
MIT, see [LICENSE](LICENSE).
