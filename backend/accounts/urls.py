from django.urls import path
from rest_framework_simplejwt.views import TokenRefreshView

from .views import (
    EmergencyContactView,
    LoginView,
    LogoutView,
    MeView,
    RegisterView,
    SettingsView,
)

urlpatterns = [
    path("register/", RegisterView.as_view(), name="register"),
    path("token/", LoginView.as_view(), name="token"),
    path("token/refresh/", TokenRefreshView.as_view(), name="token-refresh"),
    path("logout/", LogoutView.as_view(), name="logout"),
    path("me/", MeView.as_view(), name="me"),
    path("settings/", SettingsView.as_view(), name="settings"),
    path("emergency-contact/", EmergencyContactView.as_view(), name="emergency-contact"),
]
