# VisionMate

Assistive app for blind and low-vision users: take or pick a photo, get a spoken description (Egyptian Arabic or English), ask questions about it, and read handwriting out loud.

**Version:** matches the APK with sha256 starting `a2daaece` (handwriting-button build, 6 Dec 2026).

- `backend.zip`: Django REST API (SQLite, JWT auth, Gemini vision, Gemini TTS, handwriting endpoint, free tier).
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
Endpoints: `/api/health/`, `/api/auth/*`, `/api/vision/analyze/`, `/api/vision/handwriting/`, `/api/vision/speak/`, `/api/vision/history/`.

## Run the app
```
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<your-backend-host>:8000
flutter test
flutter build apk --release --dart-define=API_BASE_URL=https://<your-backend-host>
```

## Handwriting model
The handwriting button reads pages through Google's multimodal model today. The path to a model we train ourselves is in `backend/docs/handwriting-training.md` with `backend/scripts/train_handwriting.py`.

Spoken descriptions are assistive guidance, not a guarantee of safe navigation.
