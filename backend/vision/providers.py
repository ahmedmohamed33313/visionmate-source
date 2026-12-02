"""Pluggable vision-language providers.

The app never talks to a vendor directly. It asks for a provider and gets text
back. Swapping Groq for Gemini, OpenRouter, or a self-hosted Moondream/Ollama
model is one environment variable.

Supported out of the box (all free tiers, no card):
  * groq              - Llama 4 Scout / Llama 3.2 Vision on Groq's free tier
  * gemini            - Google AI Studio free tier (gemini-2.0-flash)
  * openrouter        - OpenRouter free models (":free" suffix)
  * openai_compatible - any OpenAI-shaped endpoint, including self-hosted
                        Ollama / vLLM / LM Studio serving Moondream or Florence-2
  * fallback          - no key configured: a deliberately honest offline answer
                        that says it cannot identify objects
"""
import base64
import json
import logging
import os
import time
import urllib.error
import urllib.request
from dataclasses import dataclass

from django.conf import settings

logger = logging.getLogger("vision")


@dataclass
class VisionResult:
    text: str
    provider: str
    model: str
    latency_ms: int


class ProviderError(Exception):
    code = "ai_unavailable"
    retryable = True

    def __init__(self, message, code=None, retryable=None):
        super().__init__(message)
        if code:
            self.code = code
        if retryable is not None:
            self.retryable = retryable


class ProviderTimeout(ProviderError):
    code = "ai_timeout"
    retryable = True


def build_prompt(question, language, detail_level):
    """One place that decides what the model is asked and in which language."""
    answer_language = "Arabic (natural Egyptian dialect, simple everyday words)" if language == "ar" else "English"
    length = (
        "Keep it short: two or three sentences covering only the most important things."
        if detail_level == "brief"
        else "Be thorough but easy to follow: six to nine short sentences."
    )
    base = (
        "You describe images for a blind or low-vision person who will hear your answer "
        "read aloud. Any kind of image is possible: a room, a street, a person, an object, "
        "a product, a document, a screen, food, nature, a drawing or a photo of a photo. "
        "Never assume it is an indoor navigation scene."
    )
    if question:
        return (
            f"{base} Answer the user's question about the image directly and factually. "
            f"Answer in {answer_language}. {length} If the image does not show the answer, "
            "say so plainly and describe what is visible instead. Read any relevant text exactly. "
            "Never claim a path is safe.\n\n"
            f"User question: {question}"
        )
    return (
        f"{base} Start with one sentence saying what the image is overall (the kind of scene "
        "or the main subject). Then give the useful details: the main objects and people "
        "(describe people only by what is visible, such as clothing, posture and activity; "
        "never guess identity, age or feelings as facts), colors, positions (left, right, "
        "ahead, near, far), and the setting. Read any visible text, signs, labels, numbers "
        "or screen content exactly as written, in its original language and script (never respell foreign words in another alphabet); if it is not in the answer language, add a short meaning after it. If something could be a hazard (stairs, "
        "traffic, obstacles, hot or sharp things, wet floor), mention it and where it is. "
        "Only mention things you can actually see; if something is unclear or cut off, say "
        f"so instead of guessing. Answer in {answer_language}. {length} Plain spoken sentences, "
        "no markdown, no bullet points, no emojis. Never claim a path is safe, and never say "
        "there are no people, hazards or obstacles; say only what you can see."
    )


def _post_json(url, payload, headers, timeout):
    body = json.dumps(payload).encode("utf-8")
    request = urllib.request.Request(url, data=body, method="POST")
    request.add_header("Content-Type", "application/json")
    for key, value in headers.items():
        request.add_header(key, value)
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = ""
        try:
            detail = exc.read().decode("utf-8")[:300]
        except Exception:  # pragma: no cover - defensive
            pass
        logger.warning("provider HTTP %s: %s", exc.code, detail)
        if exc.code in (401, 403):
            raise ProviderError("The AI provider rejected the API key.",
                                code="ai_unauthorized", retryable=False) from exc
        if exc.code == 429:
            raise ProviderError("The AI provider is rate limited.",
                                code="ai_rate_limited", retryable=True) from exc
        raise ProviderError(f"The AI provider returned {exc.code}.",
                            code="ai_unavailable") from exc
    except (TimeoutError, urllib.error.URLError) as exc:
        reason = getattr(exc, "reason", exc)
        if isinstance(reason, TimeoutError) or "timed out" in str(reason).lower():
            raise ProviderTimeout("The AI provider did not answer in time.") from exc
        raise ProviderError("Could not reach the AI provider.", code="ai_unavailable") from exc
    except json.JSONDecodeError as exc:
        raise ProviderError("The AI provider sent an unreadable response.") from exc


class BaseProvider:
    name = "base"
    model = ""

    def analyze(self, image_bytes, mime, prompt, timeout):
        raise NotImplementedError


class OpenAICompatibleProvider(BaseProvider):
    """Groq, OpenRouter, Together, vLLM, Ollama, LM Studio - same wire format."""

    def __init__(self, base_url, api_key, model, name="openai_compatible"):
        self.base_url = base_url.rstrip("/")
        self.api_key = api_key
        self.model = model
        self.name = name

    def analyze(self, image_bytes, mime, prompt, timeout):
        data_url = f"data:{mime};base64,{base64.b64encode(image_bytes).decode('ascii')}"
        payload = {
            "model": self.model,
            "temperature": 0.2,
            "max_tokens": 900,
            "messages": [
                {
                    "role": "user",
                    "content": [
                        {"type": "text", "text": prompt},
                        {"type": "image_url", "image_url": {"url": data_url}},
                    ],
                }
            ],
        }
        headers = {"Authorization": f"Bearer {self.api_key}"}
        if self.name == "openrouter":
            headers["HTTP-Referer"] = "https://visionmate.app"
            headers["X-Title"] = "VisionMate"
        result = _post_json(f"{self.base_url}/chat/completions", payload, headers, timeout)
        try:
            text = result["choices"][0]["message"]["content"]
        except (KeyError, IndexError, TypeError) as exc:
            raise ProviderError("The AI provider returned an unexpected body.") from exc
        return _clean(text)


class GeminiProvider(BaseProvider):
    name = "gemini"

    def __init__(self, api_key, model, base_url):
        self.api_key = api_key
        self.model = model
        self.base_url = base_url.rstrip("/")

    def analyze(self, image_bytes, mime, prompt, timeout):
        payload = {
            "contents": [
                {
                    "parts": [
                        {"text": prompt},
                        {
                            "inline_data": {
                                "mime_type": mime,
                                "data": base64.b64encode(image_bytes).decode("ascii"),
                            }
                        },
                    ]
                }
            ],
            "generationConfig": {"temperature": 0.3, "maxOutputTokens": 900},
        }
        url = f"{self.base_url}/models/{self.model}:generateContent?key={self.api_key}"
        result = _post_json(url, payload, {}, timeout)
        try:
            parts = result["candidates"][0]["content"]["parts"]
            text = "".join(part.get("text", "") for part in parts)
        except (KeyError, IndexError, TypeError) as exc:
            raise ProviderError("The AI provider returned an unexpected body.") from exc
        return _clean(text)


class FallbackProvider(BaseProvider):
    """No key configured. Says so instead of inventing a scene."""

    name = "fallback"
    model = "none"

    ARABIC = (
        "وضع بدون ذكاء اصطناعي: مفيش مفتاح للخدمة، فأنا مش قادر أقول لك إيه اللي في الصورة. "
        "الصورة {w}x{h} بكسل، والإضاءة فيها {light}. ضيف مفتاح مجاني من Groq أو Gemini "
        "عشان تسمع وصف حقيقي."
    )
    ENGLISH = (
        "Offline mode: no AI key is configured, so I cannot tell you what is in this image. "
        "The image is {w} by {h} pixels and the lighting is {light}. Add a free Groq or "
        "Gemini key to hear a real description."
    )

    def analyze(self, image_bytes, mime, prompt, timeout, width=0, height=0):
        light = self._light(image_bytes)
        arabic = "Arabic" in prompt
        template = self.ARABIC if arabic else self.ENGLISH
        word = {
            "bright": "ساطعة" if arabic else "bright",
            "dim": "ضعيفة" if arabic else "dim",
            "medium": "متوسطة" if arabic else "moderate",
        }[light]
        return _clean(template.format(w=width or "?", h=height or "?", light=word))

    @staticmethod
    def _light(image_bytes):
        import io

        from PIL import Image, ImageStat

        try:
            with Image.open(io.BytesIO(image_bytes)) as image:
                mean = ImageStat.Stat(image.convert("L")).mean[0]
        except Exception:  # pragma: no cover - validation already ran
            return "medium"
        if mean >= 170:
            return "bright"
        if mean <= 70:
            return "dim"
        return "medium"


def _clean(text):
    text = (text or "").strip()
    for prefix in ("```", "**"):
        text = text.replace(prefix, "")
    return " ".join(text.split())


def _preset_provider(key):
    preset = settings.AI_PRESETS.get(key)
    if not preset:
        return None
    api_key = os.environ.get(preset["key_env"], "")
    if not api_key:
        return None
    model = settings.AI_OPENAI_MODEL or preset["model"]
    base_url = settings.AI_OPENAI_BASE_URL or preset["base_url"]
    return OpenAICompatibleProvider(base_url, api_key, model, name=key)


def get_provider():
    """Pick a provider from configuration, in the order the README documents."""
    choice = settings.AI_PROVIDER

    if choice == "fallback":
        return FallbackProvider()
    if choice == "gemini":
        if not settings.GEMINI_API_KEY:
            return FallbackProvider()
        return GeminiProvider(settings.GEMINI_API_KEY, settings.GEMINI_MODEL,
                              settings.GEMINI_BASE_URL)
    if choice == "openai_compatible":
        if not settings.AI_OPENAI_BASE_URL or not settings.AI_OPENAI_MODEL:
            return FallbackProvider()
        return OpenAICompatibleProvider(
            settings.AI_OPENAI_BASE_URL,
            settings.AI_OPENAI_API_KEY or "not-needed",
            settings.AI_OPENAI_MODEL,
        )
    if choice in settings.AI_PRESETS:
        return _preset_provider(choice) or FallbackProvider()

    # auto: first configured provider wins
    if settings.GEMINI_API_KEY:
        return GeminiProvider(settings.GEMINI_API_KEY, settings.GEMINI_MODEL,
                              settings.GEMINI_BASE_URL)
    for key in ("groq", "openrouter"):
        provider = _preset_provider(key)
        if provider:
            return provider
    if settings.AI_OPENAI_BASE_URL and settings.AI_OPENAI_MODEL:
        return OpenAICompatibleProvider(
            settings.AI_OPENAI_BASE_URL,
            settings.AI_OPENAI_API_KEY or "not-needed",
            settings.AI_OPENAI_MODEL,
        )
    return FallbackProvider()


def describe(provider, image_bytes, mime, question, language, detail_level, width=0, height=0):
    """Call the provider with a timeout and one retry. Returns VisionResult."""
    prompt = build_prompt(question, language, detail_level)
    timeout = settings.AI_TIMEOUT_SECONDS
    attempts = 1 + max(0, settings.AI_MAX_RETRIES)
    last_error = None

    for attempt in range(attempts):
        started = time.monotonic()
        try:
            if isinstance(provider, FallbackProvider):
                text = provider.analyze(image_bytes, mime, prompt, timeout,
                                        width=width, height=height)
            else:
                text = provider.analyze(image_bytes, mime, prompt, timeout)
            latency = int((time.monotonic() - started) * 1000)
            if not text:
                raise ProviderError("The AI provider returned an empty description.")
            return VisionResult(text=text, provider=provider.name,
                                model=provider.model, latency_ms=latency)
        except ProviderError as exc:
            last_error = exc
            logger.warning("provider %s attempt %s failed: %s",
                           provider.name, attempt + 1, exc)
            if not exc.retryable:
                break
            time.sleep(0.2 * (attempt + 1))

    raise last_error
