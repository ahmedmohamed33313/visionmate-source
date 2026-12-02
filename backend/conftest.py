import io

import pytest
from django.core.files.uploadedfile import SimpleUploadedFile
from PIL import Image
from rest_framework.test import APIClient


def make_image(width=640, height=480, fmt="PNG", color=(120, 140, 160), name="scene.png"):
    buffer = io.BytesIO()
    Image.new("RGB", (width, height), color).save(buffer, format=fmt)
    buffer.seek(0)
    mime = {"PNG": "image/png", "JPEG": "image/jpeg", "WEBP": "image/webp"}[fmt]
    return SimpleUploadedFile(name, buffer.read(), content_type=mime)


@pytest.fixture
def api():
    return APIClient()


@pytest.fixture
def make_image_file():
    return make_image


@pytest.fixture
def user(db, django_user_model):
    return django_user_model.objects.create_user(
        email="shehab@example.com", password="VisionMate2026!", full_name="Shehab"
    )


@pytest.fixture
def other_user(db, django_user_model):
    return django_user_model.objects.create_user(
        email="other@example.com", password="VisionMate2026!"
    )


@pytest.fixture
def auth_api(api, user):
    response = api.post(
        "/api/auth/token/",
        {"email": "shehab@example.com", "password": "VisionMate2026!"},
        format="json",
    )
    assert response.status_code == 200, response.data
    api.credentials(HTTP_AUTHORIZATION=f"Bearer {response.data['access']}")
    return api
