import pytest
from django.core.cache import cache

from vision.models import Analysis
from vision.providers import (
    FallbackProvider,
    GeminiProvider,
    OpenAICompatibleProvider,
    ProviderError,
    ProviderTimeout,
    build_prompt,
    get_provider,
)

pytestmark = pytest.mark.django_db


@pytest.fixture(autouse=True)
def clear_throttle_cache():
    cache.clear()
    yield
    cache.clear()


class FakeProvider:
    name = "fake"
    model = "fake-vision-1"

    def __init__(self, text="A wooden door ahead, slightly to the left.", error=None):
        self.text = text
        self.error = error
        self.calls = []

    def analyze(self, image_bytes, mime, prompt, timeout):
        self.calls.append({"mime": mime, "prompt": prompt, "timeout": timeout})
        if self.error:
            raise self.error
        return self.text


@pytest.fixture
def fake_provider(monkeypatch):
    provider = FakeProvider()
    monkeypatch.setattr("vision.views.get_provider", lambda: provider)
    return provider


def test_analyze_requires_auth(api, make_image_file):
    response = api.post(
        "/api/vision/analyze/", {"image": make_image_file()}, format="multipart"
    )
    assert response.status_code == 401
    assert response.data["error"]["code"] == "not_authenticated"


def test_analyze_returns_description_and_saves_history(auth_api, make_image_file, fake_provider):
    response = auth_api.post(
        "/api/vision/analyze/", {"image": make_image_file()}, format="multipart"
    )
    assert response.status_code == 201, response.data
    assert response.data["status"] == "success"
    assert response.data["description"] == "A wooden door ahead, slightly to the left."
    assert response.data["speak"] == response.data["description"]
    assert response.data["provider"] == "fake"
    assert response.data["width"] == 640 and response.data["height"] == 480

    analysis = Analysis.objects.get(pk=response.data["id"])
    assert analysis.image
    assert analysis.byte_size > 0


def test_analyze_passes_question_through_and_answers_it(auth_api, make_image_file, fake_provider):
    response = auth_api.post(
        "/api/vision/analyze/",
        {"image": make_image_file(), "question": "Is there a door in front of me?"},
        format="multipart",
    )
    assert response.status_code == 201
    prompt = fake_provider.calls[0]["prompt"]
    assert "Is there a door in front of me?" in prompt
    assert "Arabic" in prompt


def test_analyze_english_question_uses_english_prompt(auth_api, make_image_file, fake_provider):
    auth_api.patch("/api/auth/settings/", {"language": "en"}, format="json")
    auth_api.post(
        "/api/vision/analyze/",
        {"image": make_image_file(), "question": "What colour is the wall?"},
        format="multipart",
    )
    assert "English" in fake_provider.calls[0]["prompt"]


def test_analyze_rejects_missing_image(auth_api, fake_provider):
    response = auth_api.post("/api/vision/analyze/", {}, format="multipart")
    assert response.status_code == 400
    assert response.data["error"]["code"] == "invalid_image"


def test_analyze_rejects_wrong_content_type(auth_api, fake_provider):
    from django.core.files.uploadedfile import SimpleUploadedFile

    bad = SimpleUploadedFile("notes.txt", b"hello", content_type="text/plain")
    response = auth_api.post("/api/vision/analyze/", {"image": bad}, format="multipart")
    assert response.status_code == 415
    assert response.data["error"]["code"] == "unsupported_image_type"


def test_analyze_rejects_fake_image_bytes(auth_api, fake_provider):
    from django.core.files.uploadedfile import SimpleUploadedFile

    fake = SimpleUploadedFile("scene.png", b"\x89PNG not really", content_type="image/png")
    response = auth_api.post("/api/vision/analyze/", {"image": fake}, format="multipart")
    assert response.status_code == 400
    assert response.data["error"]["code"] == "invalid_image"


def test_analyze_rejects_oversize_image(auth_api, settings, make_image_file, fake_provider):
    settings.MAX_UPLOAD_BYTES = 200
    response = auth_api.post(
        "/api/vision/analyze/", {"image": make_image_file()}, format="multipart"
    )
    assert response.status_code == 413
    assert response.data["error"]["code"] == "image_too_large"


def test_analyze_rejects_tiny_image(auth_api, make_image_file, fake_provider):
    response = auth_api.post(
        "/api/vision/analyze/", {"image": make_image_file(width=20, height=20)},
        format="multipart",
    )
    assert response.status_code == 400
    assert response.data["error"]["code"] == "invalid_image"


def test_analyze_rejects_long_question(auth_api, make_image_file, fake_provider):
    response = auth_api.post(
        "/api/vision/analyze/",
        {"image": make_image_file(), "question": "x" * 800},
        format="multipart",
    )
    assert response.status_code == 400
    assert response.data["error"]["code"] == "question_too_long"


def test_provider_timeout_returns_504_and_marks_analysis_failed(
    auth_api, monkeypatch, make_image_file
):
    provider = FakeProvider(error=ProviderTimeout("too slow"))
    monkeypatch.setattr("vision.views.get_provider", lambda: provider)

    response = auth_api.post(
        "/api/vision/analyze/", {"image": make_image_file()}, format="multipart"
    )
    assert response.status_code == 504
    assert response.data["error"]["code"] == "ai_timeout"
    assert response.data["error"]["retryable"] is True
    analysis = Analysis.objects.get(pk=response.data["error"]["details"]["analysis_id"])
    assert analysis.status == Analysis.STATUS_FAILED
    assert analysis.error_code == "ai_timeout"


def test_provider_error_returns_502_retryable(auth_api, monkeypatch, make_image_file):
    provider = FakeProvider(error=ProviderError("boom"))
    monkeypatch.setattr("vision.views.get_provider", lambda: provider)

    response = auth_api.post(
        "/api/vision/analyze/", {"image": make_image_file()}, format="multipart"
    )
    assert response.status_code == 502
    assert response.data["error"]["code"] == "ai_unavailable"
    assert response.data["error"]["retryable"] is True


def test_history_lists_only_my_analyses(auth_api, api, make_image_file, fake_provider, other_user):
    auth_api.post("/api/vision/analyze/", {"image": make_image_file()}, format="multipart")

    from rest_framework.test import APIClient

    other = APIClient()
    login = other.post(
        "/api/auth/token/",
        {"email": "other@example.com", "password": "VisionMate2026!"},
        format="json",
    )
    assert login.status_code == 200, login.data
    other.credentials(HTTP_AUTHORIZATION=f"Bearer {login.data['access']}")

    mine = auth_api.get("/api/vision/history/")
    assert mine.data["count"] == 1
    theirs = other.get("/api/vision/history/")
    assert theirs.data["count"] == 0


def test_history_detail_and_image_are_owner_only(
    auth_api, api, make_image_file, fake_provider, other_user
):
    created = auth_api.post(
        "/api/vision/analyze/", {"image": make_image_file()}, format="multipart"
    ).data
    pk = created["id"]

    assert auth_api.get(f"/api/vision/history/{pk}/").status_code == 200
    image = auth_api.get(f"/api/vision/history/{pk}/image/")
    assert image.status_code == 200
    assert image["Content-Type"] == "image/png"

    from rest_framework.test import APIClient

    other = APIClient()
    login = other.post(
        "/api/auth/token/",
        {"email": "other@example.com", "password": "VisionMate2026!"},
        format="json",
    )
    assert login.status_code == 200, login.data
    other.credentials(HTTP_AUTHORIZATION=f"Bearer {login.data['access']}")
    assert other.get(f"/api/vision/history/{pk}/").status_code == 404
    assert other.get(f"/api/vision/history/{pk}/image/").status_code == 404


def test_image_retention_setting_deletes_stored_image(auth_api, make_image_file, fake_provider):
    auth_api.patch("/api/auth/settings/", {"save_images": False}, format="json")
    response = auth_api.post(
        "/api/vision/analyze/", {"image": make_image_file()}, format="multipart"
    )
    assert response.status_code == 201
    assert response.data["has_image"] is False
    assert Analysis.objects.get(pk=response.data["id"]).image.name in ("", None)


def test_health_reports_provider_without_auth(api):
    response = api.get("/api/health/")
    assert response.status_code == 200
    assert response.data["status"] == "ok"
    assert "provider" in response.data["ai"]


# --------------------------------------------------------------------------
# Provider layer unit tests
# --------------------------------------------------------------------------

def test_prompt_asks_for_arabic_and_refuses_to_guess():
    prompt = build_prompt("", "ar", "brief")
    assert "Arabic" in prompt
    assert "Do not guess" in prompt or "Never claim" in prompt


def test_prompt_includes_the_question():
    prompt = build_prompt("What is on the table?", "en", "detailed")
    assert "What is on the table?" in prompt
    assert "English" in prompt


def test_fallback_provider_is_honest_and_offline(make_image_file):
    provider = FallbackProvider()
    data = make_image_file().read()
    text = provider.analyze(data, "image/png", build_prompt("", "en", "brief"), 5,
                            width=640, height=480)
    assert "no AI key" in text
    assert "640" in text


def test_auto_selection_without_keys_uses_fallback(settings):
    settings.AI_PROVIDER = "auto"
    settings.GEMINI_API_KEY = ""
    settings.AI_OPENAI_BASE_URL = ""
    assert get_provider().name == "fallback"


def test_auto_selection_prefers_gemini_key(settings):
    settings.AI_PROVIDER = "auto"
    settings.GEMINI_API_KEY = "test-key"
    assert isinstance(get_provider(), GeminiProvider)


def test_explicit_provider_choice_is_respected(settings):
    settings.AI_PROVIDER = "openai_compatible"
    settings.AI_OPENAI_BASE_URL = "http://127.0.0.1:11434/v1"
    settings.AI_OPENAI_MODEL = "moondream"
    provider = get_provider()
    assert isinstance(provider, OpenAICompatibleProvider)
    assert provider.model == "moondream"
