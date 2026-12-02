"""Natural Arabic speech through Gemini TTS (free tier), with a disk cache.

The app asks for audio here first and falls back to the phone's own voice when
this returns any error (quota, timeout, no key), so speech never breaks.
"""
import base64
import hashlib
import io
import json
import logging
import os
import urllib.error
import urllib.request
import wave

from django.conf import settings

logger = logging.getLogger("vision")

MODELS = ["gemini-2.5-flash-preview-tts", "gemini-3.1-flash-tts-preview"]
VOICE = os.environ.get("VISIONMATE_TTS_VOICE", "Kore")
STYLE_AR = "Read this in a warm, calm, clear Egyptian Arabic voice, at a natural unhurried pace: "
STYLE_EN = "Read this in a warm, calm, clear voice at a natural unhurried pace: "


class TTSError(Exception):
    def __init__(self, message, status=502):
        super().__init__(message)
        self.status = status


def _cache_dir():
    base = os.path.join(str(settings.MEDIA_ROOT), "tts")
    os.makedirs(base, exist_ok=True)
    return base


def _pcm_to_wav(pcm, rate=24000):
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm)
    return buf.getvalue()


def synthesize(text, language="ar"):
    key = os.environ.get("GEMINI_API_KEY", "")
    if not key:
        raise TTSError("no key", 503)
    ident = hashlib.sha256(f"{VOICE}|{language}|{text}".encode("utf-8")).hexdigest()
    path = os.path.join(_cache_dir(), ident + ".wav")
    if os.path.exists(path):
        with open(path, "rb") as fh:
            return fh.read()
    style = STYLE_AR if language == "ar" else STYLE_EN
    payload = {
        "contents": [{"parts": [{"text": style + text}]}],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": VOICE}}},
        },
    }
    last = None
    for model in MODELS:
        url = ("https://generativelanguage.googleapis.com/v1beta/models/"
               f"{model}:generateContent?key={key}")
        req = urllib.request.Request(url, data=json.dumps(payload).encode(),
                                     headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=40) as resp:
                data = json.load(resp)
            part = data["candidates"][0]["content"]["parts"][0]["inlineData"]
            raw = base64.b64decode(part["data"])
            mime = part.get("mimeType", "")
            wav = raw if raw[:4] == b"RIFF" else _pcm_to_wav(raw)
            if "rate=" in mime and raw[:4] != b"RIFF":
                rate = int(mime.split("rate=")[1].split(";")[0])
                wav = _pcm_to_wav(raw, rate)
            with open(path, "wb") as fh:
                fh.write(wav)
            return wav
        except urllib.error.HTTPError as exc:
            last = TTSError(f"tts http {exc.code}", 429 if exc.code == 429 else 502)
            logger.warning("tts %s http %s", model, exc.code)
        except Exception as exc:  # noqa: BLE001 - any failure falls to next model / client fallback
            last = TTSError("tts failed")
            logger.warning("tts %s failed: %s", model, type(exc).__name__)
    raise last or TTSError("tts failed")
