import pytest
from django.core.cache import cache
from rest_framework.test import APIClient

pytestmark = pytest.mark.django_db


@pytest.fixture(autouse=True)
def clear_throttle_cache():
    cache.clear()
    yield
    cache.clear()


def test_register_creates_user_settings_and_returns_tokens(api):
    response = api.post(
        "/api/auth/register/",
        {"email": "New@Example.com", "password": "VisionMate2026!",
         "password_confirm": "VisionMate2026!", "full_name": "New User"},
        format="json",
    )
    assert response.status_code == 201, response.data
    assert response.data["user"]["email"] == "new@example.com"
    assert response.data["tokens"]["access"]
    assert response.data["tokens"]["refresh"]


def test_register_rejects_duplicate_email(api, user):
    response = api.post(
        "/api/auth/register/",
        {"email": "shehab@example.com", "password": "VisionMate2026!",
         "password_confirm": "VisionMate2026!"},
        format="json",
    )
    assert response.status_code == 400
    assert response.data["error"]["code"] == "validation_error"
    assert response.data["error"]["retryable"] is False


def test_register_rejects_mismatched_passwords(api):
    response = api.post(
        "/api/auth/register/",
        {"email": "x@example.com", "password": "VisionMate2026!",
         "password_confirm": "different!"},
        format="json",
    )
    assert response.status_code == 400
    assert "password" in str(response.data["error"]["details"]).lower()


def test_register_rejects_weak_password(api):
    response = api.post(
        "/api/auth/register/",
        {"email": "weak@example.com", "password": "123", "password_confirm": "123"},
        format="json",
    )
    assert response.status_code == 400


def test_login_returns_user_and_tokens(api, user):
    response = api.post(
        "/api/auth/token/",
        {"email": "shehab@example.com", "password": "VisionMate2026!"},
        format="json",
    )
    assert response.status_code == 200
    assert response.data["user"]["email"] == "shehab@example.com"
    assert "access" in response.data and "refresh" in response.data


def test_login_wrong_password_uses_error_schema(api, user):
    response = api.post(
        "/api/auth/token/",
        {"email": "shehab@example.com", "password": "wrong-password"},
        format="json",
    )
    assert response.status_code == 401
    assert response.data["error"]["code"] == "not_authenticated"
    assert response.data["error"]["retryable"] is False


def test_me_requires_auth(api):
    response = api.get("/api/auth/me/")
    assert response.status_code == 401
    assert response.data["error"]["code"] == "not_authenticated"


def test_me_returns_current_user(auth_api, user):
    response = auth_api.get("/api/auth/me/")
    assert response.status_code == 200
    assert response.data["email"] == user.email


def test_refresh_rotates_and_old_refresh_stops_working(api, user):
    login = api.post(
        "/api/auth/token/",
        {"email": "shehab@example.com", "password": "VisionMate2026!"},
        format="json",
    )
    first_refresh = login.data["refresh"]

    rotated = api.post("/api/auth/token/refresh/", {"refresh": first_refresh}, format="json")
    assert rotated.status_code == 200
    assert rotated.data["access"]
    assert rotated.data["refresh"] != first_refresh

    reused = api.post("/api/auth/token/refresh/", {"refresh": first_refresh}, format="json")
    assert reused.status_code == 401


def test_logout_revokes_refresh_token(api, user):
    login = api.post(
        "/api/auth/token/",
        {"email": "shehab@example.com", "password": "VisionMate2026!"},
        format="json",
    )
    refresh = login.data["refresh"]
    api.credentials(HTTP_AUTHORIZATION=f"Bearer {login.data['access']}")

    out = api.post("/api/auth/logout/", {"refresh": refresh}, format="json")
    assert out.status_code == 200

    after = api.post("/api/auth/token/refresh/", {"refresh": refresh}, format="json")
    assert after.status_code == 401


def test_settings_get_and_patch(auth_api):
    response = auth_api.get("/api/auth/settings/")
    assert response.status_code == 200
    assert response.data["language"] == "ar"

    patched = auth_api.patch(
        "/api/auth/settings/",
        {"language": "en", "speech_rate": 0.8, "detail_level": "brief"},
        format="json",
    )
    assert patched.status_code == 200
    assert patched.data["language"] == "en"
    assert patched.data["speech_rate"] == 0.8


def test_settings_rejects_out_of_range_speech_rate(auth_api):
    response = auth_api.patch("/api/auth/settings/", {"speech_rate": 5}, format="json")
    assert response.status_code == 400
    assert response.data["error"]["code"] == "validation_error"


def test_emergency_contact_roundtrip(auth_api):
    response = auth_api.patch(
        "/api/auth/emergency-contact/",
        {"name": "Mona", "phone": "+201000000000", "relationship": "sister",
         "notify_on_failure": True},
        format="json",
    )
    assert response.status_code == 200
    assert response.data["name"] == "Mona"

    read = auth_api.get("/api/auth/emergency-contact/")
    assert read.data["phone"] == "+201000000000"
    assert read.data["notify_on_failure"] is True


def test_settings_are_per_user(auth_api, api, other_user):
    auth_api.patch("/api/auth/settings/", {"language": "en"}, format="json")

    login = api.post(
        "/api/auth/token/",
        {"email": "other@example.com", "password": "VisionMate2026!"},
        format="json",
    )
    api.credentials(HTTP_AUTHORIZATION=f"Bearer {login.data['access']}")
    response = api.get("/api/auth/settings/")
    assert response.data["language"] == "ar"
