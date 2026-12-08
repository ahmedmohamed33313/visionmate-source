from django.conf import settings
from django.conf.urls.static import static
from django.contrib import admin
from django.urls import include, path

from vision.letter_api import LetterPublicView, LetterView, letter_test_page
from vision.views import health

urlpatterns = [
    path("admin/", admin.site.urls),
    path("api/auth/", include("accounts.urls")),
    path("api/vision/", include("vision.urls")),
    path("api/health/", health, name="health"),
    path("api/vision/letter/", LetterView.as_view(), name="letter"),
    path("api/vision/letter/public/", LetterPublicView.as_view(), name="letter-public"),
    path("letter-test/", letter_test_page, name="letter-test"),
]

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
