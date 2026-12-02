"""One error shape for every failure the mobile app can hit.

    {"error": {"code": "...", "message": "...", "retryable": true|false, "details": {...}}}

The Flutter client maps `code` to a spoken sentence, so the codes are part of
the contract and must stay stable.
"""
from rest_framework import status
from rest_framework.exceptions import APIException, Throttled
from rest_framework.views import exception_handler as drf_exception_handler

RETRYABLE_CODES = {
    "ai_timeout",
    "ai_unavailable",
    "service_unavailable",
    "throttled",
    "server_error",
}


class VisionMateError(APIException):
    status_code = status.HTTP_400_BAD_REQUEST
    default_code = "error"
    default_detail = "Request could not be completed."
    retryable = False

    def __init__(self, message=None, code=None, details=None, retryable=None):
        self.code = code or self.default_code
        self.message = message or self.default_detail
        self.details = details or {}
        if retryable is not None:
            self.retryable = retryable
        super().__init__(detail=self.message, code=self.code)


class ImageTooLarge(VisionMateError):
    status_code = status.HTTP_413_REQUEST_ENTITY_TOO_LARGE
    default_code = "image_too_large"
    default_detail = "The image is larger than the allowed size."


class UnsupportedImageType(VisionMateError):
    status_code = status.HTTP_415_UNSUPPORTED_MEDIA_TYPE
    default_code = "unsupported_image_type"
    default_detail = "Only JPEG, PNG and WebP images are supported."


class InvalidImage(VisionMateError):
    status_code = status.HTTP_400_BAD_REQUEST
    default_code = "invalid_image"
    default_detail = "The file could not be read as an image."


class AIUnavailable(VisionMateError):
    status_code = status.HTTP_502_BAD_GATEWAY
    default_code = "ai_unavailable"
    default_detail = "The description service is not available right now."
    retryable = True


class AITimeout(VisionMateError):
    status_code = status.HTTP_504_GATEWAY_TIMEOUT
    default_code = "ai_timeout"
    default_detail = "The description took too long."
    retryable = True


def _detail_to_message(detail):
    if isinstance(detail, str):
        return detail
    if isinstance(detail, dict):
        # DRF wraps single errors as {"detail": ErrorDetail, "code": "..."}
        if set(detail.keys()) <= {"detail", "code"} and "detail" in detail:
            return str(detail["detail"])
        parts = []
        for field, value in detail.items():
            text = _detail_to_message(value)
            parts.append(f"{field}: {text}" if field != "non_field_errors" else text)
        return " ".join(parts)
    if isinstance(detail, (list, tuple)):
        return " ".join(_detail_to_message(item) for item in detail)
    return str(detail)


def api_exception_handler(exc, context):
    response = drf_exception_handler(exc, context)
    if response is None:
        return None

    code = getattr(exc, "code", None) or getattr(exc, "default_code", "error")
    details = {}

    if isinstance(exc, VisionMateError):
        message = exc.message
        details = exc.details
        retryable = exc.retryable
        code = exc.code
    elif isinstance(exc, Throttled):
        message = "Too many requests. Try again shortly."
        code = "throttled"
        retryable = True
    else:
        message = _detail_to_message(response.data)
        retryable = code in RETRYABLE_CODES
        if isinstance(response.data, dict) and "detail" not in response.data:
            details = response.data
            code = code if code != "invalid" else "validation_error"
        if response.status_code == 401:
            code = "not_authenticated"
        elif response.status_code == 403:
            code = "permission_denied"
        elif response.status_code == 404:
            code = "not_found"
        elif response.status_code >= 500:
            code = "server_error"
            retryable = True

    if response.status_code >= 500:
        retryable = True

    response.data = {
        "error": {
            "code": code,
            "message": message,
            "retryable": bool(retryable),
            "details": details,
        }
    }
    return response
