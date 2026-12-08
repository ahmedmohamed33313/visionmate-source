"""Single-letter endpoints: one photo in, the letter spoken out.

Self-contained on purpose: everything the feature needs lives in this module
plus vision/letters.py and vision/data/ahcd_letter.npz, so deploying it means
copying files and adding three URL routes, nothing else.

  POST /api/vision/letter/          signed-in app (JWT), 300/hour per user
  POST /api/vision/letter/public/   open test endpoint, 30/hour per IP
  GET  /letter-test/                open RTL test page for a phone browser
"""
import json
import time

from django.http import HttpResponse
from rest_framework import status
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import AnonRateThrottle, UserRateThrottle
from rest_framework.views import APIView

from config.errors import InvalidImage, VisionMateError
from vision.letters import recognize
from vision.validation import validate_upload


class LetterNotFound(VisionMateError):
    status_code = status.HTTP_422_UNPROCESSABLE_ENTITY
    default_code = "letter_not_found"
    default_detail = "No letter could be found in the photo. Fill the frame with one letter."


class LetterUserThrottle(UserRateThrottle):
    scope = "letter"
    rate = "300/hour"


class LetterAnonThrottle(AnonRateThrottle):
    scope = "letter_public"
    rate = "30/hour"


def _run(request):
    upload = request.FILES.get("image")
    if upload is None:
        raise InvalidImage("Attach the photo as the multipart field named 'image'.")

    language = (request.data.get("language") or "ar").lower()
    if language not in {"ar", "en"}:
        language = "ar"

    image_bytes, mime, width, height = validate_upload(upload)
    started = time.monotonic()
    result = recognize(image_bytes)
    elapsed_ms = int((time.monotonic() - started) * 1000)

    if not result.get("found"):
        raise LetterNotFound(
            "No letter could be found in the photo. Fill the frame with one letter and try again.",
            details={"components": result.get("components", 0)},
        )

    result["speak"] = result["spoken"][language]
    result["language"] = language
    result["latency_ms"] = elapsed_ms
    result["image"] = {"width": width, "height": height, "mime": mime}
    return result


class LetterView(APIView):
    """POST /api/vision/letter/ - the app's signed-in endpoint."""

    permission_classes = [IsAuthenticated]
    throttle_classes = [LetterUserThrottle]

    def post(self, request):
        return Response(_run(request), status=status.HTTP_200_OK)


class LetterPublicView(APIView):
    """POST /api/vision/letter/public/ - the open test endpoint, IP rate-limited."""

    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [LetterAnonThrottle]

    def post(self, request):
        return Response(_run(request), status=status.HTTP_200_OK)


PAGE = """<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>تعرّف على حرف - VisionMate</title>
<style>
  :root { color-scheme: light dark; }
  body { font-family: system-ui, -apple-system, "Segoe UI", Tahoma, sans-serif; margin: 0;
         background: #0f172a; color: #f3f6fb; }
  main { max-width: 560px; margin: 0 auto; padding: 20px 18px 40px; }
  h1 { font-size: 22px; margin: 8px 0 4px; }
  p.lead { color: #aab8cf; line-height: 1.6; margin: 0 0 18px; font-size: 15px; }
  .picks { display: flex; gap: 10px; }
  label.file { flex: 1; background: #1a2842; border: 1px dashed #3a5a86; border-radius: 14px;
               padding: 20px 10px; text-align: center; font-size: 16px; cursor: pointer; line-height: 1.5; }
  label.file small { display: block; color: #8fa3c0; font-size: 12px; margin-top: 2px; }
  input[type=file] { display: none; }
  img#preview { width: 100%; border-radius: 14px; margin-top: 14px; display: none; }
  button { width: 100%; margin-top: 14px; padding: 16px; font-size: 18px; font-weight: 600;
           border: 0; border-radius: 14px; background: #5bb0ff; color: #06101f; }
  button:disabled { opacity: .55; }
  .card { margin-top: 18px; background: #121c2e; border: 1px solid #263754; border-radius: 18px;
          padding: 18px; display: none; }
  .big { font-size: 64px; line-height: 1; font-weight: 700; text-align: center; margin: 6px 0 2px; }
  .name { text-align: center; font-size: 20px; color: #f3f6fb; }
  .conf { text-align: center; color: #aab8cf; margin-top: 4px; }
  .bar { height: 10px; border-radius: 6px; background: #1a2842; overflow: hidden; margin-top: 6px; }
  .bar > i { display: block; height: 100%; background: #5bb0ff; }
  .row { display: flex; align-items: center; gap: 10px; margin-top: 10px; }
  .row .ch { width: 34px; font-size: 22px; }
  .row .pct { width: 54px; text-align: left; color: #aab8cf; font-size: 14px; }
  .row .bar { flex: 1; margin-top: 0; }
  .err { margin-top: 16px; padding: 14px; border-radius: 14px; background: #2a1a1a;
         border: 1px solid #7f3b3b; color: #ffd7d7; display: none; line-height: 1.6; }
  .meta { margin-top: 12px; font-size: 13px; color: #6b7c96; text-align: center; }
  .hint { margin-top: 10px; font-size: 13px; color: #6b7c96; }
</style>
</head>
<body>
<main>
  <h1>تعرّف على حرف</h1>
  <p class="lead">صوّر حرف واحد بخط إيدك واملأ الكادر بيه. الصفحة تقرا الحرف وتقولك نسبة الثقة وأقرب ٣ احتمالات.</p>

  <div class="picks">
    <label class="file" for="photo_camera">📷 صوّر حرف<small>كاميرا الموبايل</small></label>
    <label class="file" for="photo_gallery">🖼️ من المعرض<small>صورة محفوظة على الجهاز</small></label>
  </div>
  <input id="photo_camera" type="file" accept="image/*" capture="environment">
  <input id="photo_gallery" type="file" accept="image/*">
  <img id="preview" alt="">
  <button id="go" disabled>اقرأ الحرف</button>

  <div class="card" id="card">
    <div class="big" id="letter"></div>
    <div class="name" id="name"></div>
    <div class="conf" id="conf"></div>
    <div id="top"></div>
    <div class="meta" id="meta"></div>
  </div>
  <div class="err" id="err"></div>
  <p class="hint">الصفحة للتجربة بس، ومحدودة الاستخدام لكل جهاز. الموديل متدرب على صور حروف مقصوصة، فلما تكون الصورة وحشة أو الحرف مش واضح الثقة بتقل.</p>
</main>
<script>
const camera = document.getElementById('photo_camera');
const gallery = document.getElementById('photo_gallery');
const preview = document.getElementById('preview');
const go = document.getElementById('go');
const card = document.getElementById('card');
const err = document.getElementById('err');
let picked = null;

function onPicked(event) {
  const input = event.target;
  const file = input.files && input.files[0];
  if (!file) return;
  picked = file;
  // the other input keeps a stale file; clear it so one source is always the truth
  (input === camera ? gallery : camera).value = '';
  preview.src = URL.createObjectURL(file);
  preview.style.display = 'block';
  go.disabled = false;
  card.style.display = 'none';
  err.style.display = 'none';
}

camera.addEventListener('change', onPicked);
gallery.addEventListener('change', onPicked);

go.addEventListener('click', async () => {
  const file = picked;
  if (!file) return;
  go.disabled = true;
  go.textContent = 'بيقرا…';
  card.style.display = 'none';
  err.style.display = 'none';
  const form = new FormData();
  form.append('image', file);
  form.append('language', 'ar');
  try {
    const res = await fetch('/api/vision/letter/public/', { method: 'POST', body: form });
    const data = await res.json();
    if (!res.ok) {
      const message = (data && data.error && data.error.message) || 'حصل خطأ. جرب تاني.';
      err.textContent = message;
      err.style.display = 'block';
    } else {
      document.getElementById('letter').textContent = data.letter;
      document.getElementById('name').textContent = data.name_ar;
      document.getElementById('conf').textContent = 'الثقة ' + Math.round(data.confidence * 100) + '٪';
      const top = document.getElementById('top');
      top.innerHTML = '';
      (data.top3 || []).forEach(g => {
        const row = document.createElement('div');
        row.className = 'row';
        row.innerHTML = '<div class="ch"></div><div class="bar"><i></i></div><div class="pct"></div>';
        row.querySelector('.ch').textContent = g.letter;
        row.querySelector('i').style.width = Math.round(g.probability * 100) + '%';
        row.querySelector('.pct').textContent = Math.round(g.probability * 100) + '٪';
        top.appendChild(row);
      });
      document.getElementById('meta').textContent = data.latency_ms + ' ms · ' + data.model;
      card.style.display = 'block';
    }
  } catch (e) {
    err.textContent = 'مش قادر أوصل للسيرفر. جرب تاني.';
    err.style.display = 'block';
  } finally {
    go.disabled = false;
    go.textContent = 'اقرأ الحرف';
  }
});
</script>
</body>
</html>
"""


def letter_test_page(request):
    """GET /letter-test/ - the open page, no login."""
    return HttpResponse(PAGE, content_type="text/html; charset=utf-8")
