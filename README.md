# VisionMate

Assistive app for blind and low-vision users: take or pick a photo, get a spoken description (Egyptian Arabic or English) and ask questions about it.

- `backend/` Django REST API (SQLite, JWT auth, Gemini vision + Gemini TTS, free tier).
- `mobile/` Flutter app (Android).

No secrets are stored here. The backend reads its keys from a `.env` file you create (see `backend/.env.example`).

## Run the backend
```
cd backend
python3 -m venv venv && . venv/bin/activate
pip install -r requirements.txt
cp .env.example .env          # then set DJANGO_SECRET_KEY and GEMINI_API_KEY (free: https://aistudio.google.com/apikey)
python manage.py migrate
python manage.py runserver 0.0.0.0:8000
pytest                        # backend tests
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
Descriptions longer than 50 characters are spoken with the server's Gemini voice and fall back to the phone's voice if the server voice is unavailable (quota, no internet).

Spoken descriptions are assistive guidance, not a guarantee of safe navigation.
