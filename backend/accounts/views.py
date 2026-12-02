from django.contrib.auth import get_user_model
from rest_framework import generics, status
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.exceptions import TokenError
from rest_framework_simplejwt.tokens import RefreshToken
from rest_framework_simplejwt.views import TokenObtainPairView

from .models import EmergencyContact, UserSettings
from .serializers import (
    EmergencyContactSerializer,
    RegisterSerializer,
    SettingsSerializer,
    UserSerializer,
)

User = get_user_model()


def tokens_for(user):
    refresh = RefreshToken.for_user(user)
    return {"refresh": str(refresh), "access": str(refresh.access_token)}


class RegisterView(APIView):
    permission_classes = [AllowAny]
    throttle_scope = "auth"

    def post(self, request):
        serializer = RegisterSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = serializer.save()
        return Response(
            {"user": UserSerializer(user).data, "tokens": tokens_for(user)},
            status=status.HTTP_201_CREATED,
        )


class LoginView(TokenObtainPairView):
    """POST /api/auth/token/ -> access + refresh + user, so the app needs one call."""

    permission_classes = [AllowAny]
    throttle_scope = "auth"

    def post(self, request, *args, **kwargs):
        response = super().post(request, *args, **kwargs)
        email = (request.data.get("email") or "").lower()
        user = User.objects.filter(email=email).first()
        if response.status_code == 200 and user is not None:
            response.data["user"] = UserSerializer(user).data
        return response


class LogoutView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        refresh = request.data.get("refresh")
        if not refresh:
            return Response(
                {"error": {"code": "missing_refresh_token",
                           "message": "A refresh token is required.",
                           "retryable": False, "details": {}}},
                status=status.HTTP_400_BAD_REQUEST,
            )
        try:
            RefreshToken(refresh).blacklist()
        except TokenError:
            # Already revoked or invalid: the outcome the client wants is the same.
            pass
        return Response({"detail": "Signed out."})


class MeView(generics.RetrieveUpdateAPIView):
    serializer_class = UserSerializer
    permission_classes = [IsAuthenticated]

    def get_object(self):
        return self.request.user


class SettingsView(APIView):
    permission_classes = [IsAuthenticated]

    def _get(self, user):
        obj, _ = UserSettings.objects.get_or_create(user=user)
        return obj

    def get(self, request):
        return Response(SettingsSerializer(self._get(request.user)).data)

    def patch(self, request):
        serializer = SettingsSerializer(self._get(request.user), data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(serializer.data)


class EmergencyContactView(APIView):
    permission_classes = [IsAuthenticated]

    def _get(self, user):
        obj, _ = EmergencyContact.objects.get_or_create(user=user)
        return obj

    def get(self, request):
        return Response(EmergencyContactSerializer(self._get(request.user)).data)

    def patch(self, request):
        serializer = EmergencyContactSerializer(
            self._get(request.user), data=request.data, partial=True
        )
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(serializer.data)
