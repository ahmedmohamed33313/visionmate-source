#!/usr/bin/env bash
# End-to-end smoke test against a running server.
#   python manage.py runserver 127.0.0.1:8000 &
#   bash scripts/e2e_curl.sh http://127.0.0.1:8000 /tmp/room.png
set -u
BASE="${1:-http://127.0.0.1:8000}"
IMG="${2:-/tmp/room.png}"
EMAIL="e2e$(date +%s)@example.com"
PW="VisionMate2026!"

say() { printf '\n== %s\n' "$1"; }

say "register"
curl -s -X POST "$BASE/api/auth/register/" -H 'Content-Type: application/json' \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PW\",\"password_confirm\":\"$PW\",\"full_name\":\"E2E\"}" \
  -o /tmp/e2e_reg.json -w 'HTTP %{http_code}\n'
python3 - <<'PY'
import json
d=json.load(open('/tmp/e2e_reg.json'))
print('user:', d['user']['email'], '| access token:', bool(d['tokens']['access']))
PY

say "login"
curl -s -X POST "$BASE/api/auth/token/" -H 'Content-Type: application/json' \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PW\"}" -o /tmp/e2e_login.json -w 'HTTP %{http_code}\n'
ACCESS=$(python3 -c "import json;print(json.load(open('/tmp/e2e_login.json'))['access'])")
REFRESH=$(python3 -c "import json;print(json.load(open('/tmp/e2e_login.json'))['refresh'])")

say "analyze: description"
curl -s -X POST "$BASE/api/vision/analyze/" -H "Authorization: Bearer $ACCESS" \
  -F "image=@$IMG" -o /tmp/e2e_a1.json -w 'HTTP %{http_code}\n'
python3 - <<'PY'
import json
d=json.load(open('/tmp/e2e_a1.json'))
print('id=%s status=%s provider=%s model=%s %sx%s %sms' % (d['id'], d['status'], d['provider'], d['model'], d['width'], d['height'], d['latency_ms']))
print('text:', d['description'][:180])
PY

say "analyze: question (visual QA)"
curl -s -X POST "$BASE/api/vision/analyze/" -H "Authorization: Bearer $ACCESS" \
  -F "image=@$IMG" -F "question=Is there a door in front of me?" -F "language=en" \
  -o /tmp/e2e_a2.json -w 'HTTP %{http_code}\n'
python3 - <<'PY'
import json
d=json.load(open('/tmp/e2e_a2.json'))
print('question:', d['question'], '| language:', d['language'])
print('text:', d['description'][:180])
PY

say "history"
curl -s "$BASE/api/vision/history/" -H "Authorization: Bearer $ACCESS" -o /tmp/e2e_h.json -w 'HTTP %{http_code}\n'
python3 - <<'PY'
import json
d=json.load(open('/tmp/e2e_h.json'))
print('count:', d['count'])
for r in d['results']:
    print(' -', r['id'], r['status'], '|', r['preview'][:60])
PY

say "bad upload (text renamed .png)"
printf 'not an image' > /tmp/e2e_fake.png
curl -s -X POST "$BASE/api/vision/analyze/" -H "Authorization: Bearer $ACCESS" \
  -F "image=@/tmp/e2e_fake.png;type=image/png" -w ' HTTP %{http_code}\n' | head -c 300

say "unauthenticated history"
curl -s "$BASE/api/vision/history/" -w ' HTTP %{http_code}\n' | head -c 300

say "health"
curl -s "$BASE/api/health/" -w ' HTTP %{http_code}\n' | head -c 300

say "logout, then try the same refresh token"
curl -s -X POST "$BASE/api/auth/logout/" -H "Authorization: Bearer $ACCESS" \
  -H 'Content-Type: application/json' -d "{\"refresh\":\"$REFRESH\"}" -w ' HTTP %{http_code}\n' | head -c 300
curl -s -X POST "$BASE/api/auth/token/refresh/" -H 'Content-Type: application/json' \
  -d "{\"refresh\":\"$REFRESH\"}" -w ' HTTP %{http_code}\n' | head -c 300
printf '\n'
