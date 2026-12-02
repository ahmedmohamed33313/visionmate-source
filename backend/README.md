# VisionMate backend (Django)

REST API for the VisionMate smart-glasses app: JWT auth, image upload, AI scene
description and visual question answering, per-user history, user settings and
an emergency contact.

## Endpoints (matching the project deck, slide 07)

| Method | Endpoint | Purpose |
| --- | --- | --- |
| POST | `/api/auth/register/` | Register, returns user + access + refresh |
| POST | `/api/auth/token/` | Login, returns access + refresh + user |
| POST | `/api/auth/token/refresh/` | Refresh (rotates, old token is blacklisted) |
| POST | `/api/auth/logout/` | Revoke the refresh token |
| GET/PATCH | `/api/auth/me/` | Current user |
| GET/PATCH | `/api/auth/settings/` | Language, speech rate, contrast, image retention |
| GET/PATCH | `/api/auth/emergency-contact/` | Emergency contact |
| POST | `/api/vision/analyze/` | multipart `image` (+ optional `question`, `language`) |
| GET | `/api/vision/history/` | Paginated history |
| GET | `/api/vision/history/<id>/` | One analysis |
| GET | `/api/vision/history/<id>/image/` | Owner-only image bytes |
| GET | `/api/health/` | Status + which AI provider is live |

`/api/vision/history/<id>/image/` and `/api/health/` are additions; everything
else is exactly the inventory in the deck.

## Error contract

Every failure, from validation to a dead AI provider, returns the same shape:

```json
{"error": {"code": "ai_timeout", "message": "The description service did not answer in time. Try again.",
           "retryable": true, "details": {"analysis_id": 12}}}
```

The Flutter app speaks `message` and shows a retry button when `retryable` is
true. Codes: `validation_error`, `not_authenticated`, `permission_denied`,
`not_found`, `invalid_image`, `image_too_large`, `unsupported_image_type`,
`question_too_long`, `throttled`, `ai_timeout`, `ai_unavailable`,
`ai_rate_limited`, `ai_unauthorized`, `server_error`.

## AI: description and visual questions

One call does both. Without `question` the model describes the scene; with
`question` it answers that question about the image (visual question answering).
The answer language follows `language` (`ar` or `en`), defaulting to the user's
saved setting. The prompt tells the model never to invent what it cannot see and
never to claim a path is safe.

Providers, all free tiers, chosen with `VISIONMATE_AI_PROVIDER`:

| Value | What it is | What you need |
| --- | --- | --- |
| `gemini` | Google AI Studio, `gemini-2.0-flash` | `GEMINI_API_KEY` (free, no card) |
| `groq` | Llama 4 Scout vision on Groq | `GROQ_API_KEY` (free tier) |
| `openrouter` | OpenRouter `:free` vision models | `OPENROUTER_API_KEY` (free models) |
| `openai_compatible` | any OpenAI-shaped endpoint | base URL + model |
| `ollama` | self-hosted open model, e.g. Moondream | `ollama pull moondream` |
| `fallback` | no key: says it cannot see | nothing |

`auto` picks the first one that has a key. With no key at all the API still
works end to end and returns an honest "I cannot tell you what is in this image"
instead of making something up.

Self-hosting an open model (no API key, no internet needed at request time):

```bash
ollama pull moondream        # ~1.7 GB, runs on CPU
VISIONMATE_AI_PROVIDER=openai_compatible \
VISIONMATE_AI_BASE_URL=http://127.0.0.1:11434/v1 \
VISIONMATE_AI_MODEL=moondream python manage.py runserver
```

## Run locally

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env          # optional: export the values, or use the defaults
python manage.py migrate
python manage.py runserver
```

Tests: `pytest` (36 tests: auth, rotation, revocation, ownership isolation,
image validation, provider timeouts and errors, retention, provider selection).

## Security notes

- Access tokens 15 min, refresh 7 days, rotation on refresh, blacklisted on
  logout and on rotation.
- Every analysis is scoped to its owner; another user gets 404, not 403, so the
  API does not confirm that an id exists.
- Uploads are checked three ways: size, declared MIME, and the real bytes are
  decoded with Pillow (a text file renamed `.png` is rejected).
- Images are never logged. `save_images=false` in settings deletes the stored
  image right after analysis and keeps only the text.
- Rate limits: 60 analyses/hour per user, 20 auth calls/hour per IP.
- `CORS_ALLOW_ALL` is for local development only; set `CORS_ALLOWED_ORIGINS` in
  production.
