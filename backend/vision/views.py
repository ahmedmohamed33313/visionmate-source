import logging

from django.conf import settings
from django.http import FileResponse
from rest_framework import status
from rest_framework.generics import ListAPIView, RetrieveAPIView
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import UserRateThrottle
from rest_framework.views import APIView
from django.http import HttpResponse

from accounts.models import UserSettings
from config.errors import AITimeout, AIUnavailable, InvalidImage, VisionMateError
from config.pagination import StandardPagination

from .models import Analysis
from .providers import ProviderError, ProviderTimeout, describe, get_provider
from .tts import TTSError, synthesize
from .serializers import AnalysisDetailSerializer, AnalysisListSerializer
from .validation import validate_upload

logger = logging.getLogger("vision")


@api_view(["GET"])
@permission_classes([AllowAny])
def health(request):
    provider = get_provider()
    return Response(
        {
            "status": "ok",
            "ai": {
                "provider": provider.name,
                "model": provider.model or "none",
                "configured": provider.name != "fallback",
            },
        }
    )


class AnalyzeView(APIView):
    """POST /api/vision/analyze/  (multipart: image, optional question, language)

    Image in, spoken-ready text out. A plain description by default, a visual
    answer when `question` is present.
    """

    permission_classes = [IsAuthenticated]
    throttle_scope = "analyze"

    def post(self, request):
        upload = request.FILES.get("image")
        if upload is None:
            raise InvalidImage("Attach the image as the multipart field named 'image'.")

        question = (request.data.get("question") or "").strip()
        if len(question) > settings.MAX_QUESTION_CHARS:
            raise VisionMateError(
                f"The question is longer than {settings.MAX_QUESTION_CHARS} characters.",
                code="question_too_long",
            )

        user_settings, _ = UserSettings.objects.get_or_create(user=request.user)
        language = (request.data.get("language") or user_settings.language or "ar").lower()
        if language not in {"ar", "en"}:
            language = "ar"

        image_bytes, mime, width, height = validate_upload(upload)

        analysis = Analysis.objects.create(
            user=request.user,
            image=upload,
            original_name=(upload.name or "")[:255],
            mime_type=mime,
            byte_size=len(image_bytes),
            width=width,
            height=height,
            question=question,
            language=language,
            status=Analysis.STATUS_PENDING,
        )

        provider = get_provider()
        try:
            result = describe(
                provider,
                image_bytes,
                mime,
                question=question,
                language=language,
                detail_level=user_settings.detail_level,
                width=width,
                height=height,
            )
        except ProviderTimeout as exc:
            self._fail(analysis, "ai_timeout", str(exc))
            raise AITimeout(
                "The description service did not answer in time. Try again.",
                details={"analysis_id": analysis.pk},
            ) from exc
        except ProviderError as exc:
            self._fail(analysis, exc.code, str(exc))
            raise AIUnavailable(
                "The description service is unavailable right now. Try again.",
                details={"analysis_id": analysis.pk, "provider": provider.name},
            ) from exc

        analysis.status = Analysis.STATUS_SUCCESS
        analysis.description = result.text
        analysis.provider = result.provider
        analysis.model = result.model
        analysis.latency_ms = result.latency_ms
        analysis.save()

        if not user_settings.save_images:
            analysis.image.delete(save=False)
            analysis.image = None
            analysis.save(update_fields=["image"])

        data = AnalysisDetailSerializer(analysis, context={"request": request}).data
        data["speak"] = result.text
        return Response(data, status=status.HTTP_201_CREATED)

    @staticmethod
    def _fail(analysis, code, message):
        analysis.status = Analysis.STATUS_FAILED
        analysis.error_code = code[:40]
        analysis.error_message = (message or "")[:300]
        analysis.save(update_fields=["status", "error_code", "error_message", "updated_at"])


class HistoryListView(ListAPIView):
    serializer_class = AnalysisListSerializer
    permission_classes = [IsAuthenticated]
    pagination_class = StandardPagination

    def get_queryset(self):
        queryset = Analysis.objects.filter(user=self.request.user)
        status_filter = self.request.query_params.get("status")
        if status_filter in dict(Analysis.STATUS_CHOICES):
            queryset = queryset.filter(status=status_filter)
        q = self.request.query_params.get("q")
        if q:
            queryset = queryset.filter(description__icontains=q)
        return queryset


class HistoryDetailView(RetrieveAPIView):
    serializer_class = AnalysisDetailSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return Analysis.objects.filter(user=self.request.user)


class HistoryImageView(APIView):
    """Protected image endpoint: only the owner can fetch their own capture."""

    permission_classes = [IsAuthenticated]

    def get(self, request, pk):
        analysis = Analysis.objects.filter(user=request.user, pk=pk).first()
        if analysis is None or not analysis.image:
            return Response(
                {"error": {"code": "not_found", "message": "Image not found.",
                           "retryable": False, "details": {}}},
                status=status.HTTP_404_NOT_FOUND,
            )
        return FileResponse(
            analysis.image.open("rb"),
            content_type=analysis.mime_type or "application/octet-stream",
        )


class SpeakThrottle(UserRateThrottle):
    scope = "speak"
    rate = "150/hour"


class SpeakView(APIView):
    """POST /api/vision/speak/  {text, language} -> audio/wav (Gemini TTS).

    Clients must fall back to on-device speech on any non-200 answer.
    """

    permission_classes = [IsAuthenticated]
    throttle_classes = [SpeakThrottle]

    def post(self, request):
        text = (request.data.get("text") or "").strip()
        language = (request.data.get("language") or "ar").lower()
        if language not in {"ar", "en"}:
            language = "ar"
        if not text:
            return Response({"error": {"code": "empty_text", "message": "No text."}}, status=400)
        text = text[:1500]
        try:
            audio = synthesize(text, language)
        except TTSError as exc:
            return Response({"error": {"code": "tts_unavailable", "message": str(exc)}},
                            status=exc.status)
        return HttpResponse(audio, content_type="audio/wav")
