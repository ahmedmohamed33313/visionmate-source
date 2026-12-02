from rest_framework import serializers

from .models import Analysis


class AnalysisListSerializer(serializers.ModelSerializer):
    preview = serializers.SerializerMethodField()
    has_image = serializers.SerializerMethodField()

    class Meta:
        model = Analysis
        fields = ("id", "status", "question", "language", "preview", "provider",
                  "created_at", "has_image")

    def get_preview(self, obj):
        return (obj.description or "")[:120]

    def get_has_image(self, obj):
        return bool(obj.image)


class AnalysisDetailSerializer(serializers.ModelSerializer):
    image_url = serializers.SerializerMethodField()
    has_image = serializers.SerializerMethodField()

    class Meta:
        model = Analysis
        fields = (
            "id", "status", "question", "language", "description", "provider", "model",
            "latency_ms", "width", "height", "byte_size", "mime_type", "image_url",
            "has_image", "error_code", "error_message", "created_at",
        )

    def get_has_image(self, obj):
        return bool(obj.image)

    def get_image_url(self, obj):
        if not obj.image:
            return None
        request = self.context.get("request")
        path = f"/api/vision/history/{obj.pk}/image/"
        return request.build_absolute_uri(path) if request else path
