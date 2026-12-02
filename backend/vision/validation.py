"""Upload validation. Nothing reaches the AI provider without passing through here."""
import io

from django.conf import settings
from PIL import Image, UnidentifiedImageError

from config.errors import ImageTooLarge, InvalidImage, UnsupportedImageType


def validate_upload(upload):
    """Return (image_bytes, mime, width, height) or raise a VisionMateError."""
    size = getattr(upload, "size", 0) or 0
    if size <= 0:
        raise InvalidImage("The uploaded file is empty.")
    if size > settings.MAX_UPLOAD_BYTES:
        raise ImageTooLarge(
            f"The image is {size // (1024 * 1024)} MB. The limit is "
            f"{settings.MAX_UPLOAD_BYTES // (1024 * 1024)} MB."
        )

    mime = (getattr(upload, "content_type", "") or "").lower()
    if mime not in settings.ALLOWED_IMAGE_TYPES:
        raise UnsupportedImageType(
            f"Received {mime or 'unknown content type'}. Send a JPEG, PNG or WebP image."
        )

    upload.seek(0)
    data = upload.read()
    upload.seek(0)

    try:
        with Image.open(io.BytesIO(data)) as probe:
            probe.verify()
        with Image.open(io.BytesIO(data)) as probe:
            width, height = probe.size
            real_format = (probe.format or "").lower()
    except (UnidentifiedImageError, OSError, ValueError) as exc:
        raise InvalidImage("The file could not be read as an image.") from exc

    expected = {"image/jpeg": "jpeg", "image/png": "png", "image/webp": "webp"}[mime]
    if real_format and real_format != expected:
        raise UnsupportedImageType(
            f"The file is a {real_format} image but was sent as {mime}."
        )

    if width * height > settings.MAX_IMAGE_PIXELS:
        raise InvalidImage("The image has too many pixels to process safely.")
    if min(width, height) < settings.MIN_IMAGE_EDGE:
        raise InvalidImage(
            f"The image is {width}x{height}. The smallest side must be at least "
            f"{settings.MIN_IMAGE_EDGE} pixels."
        )

    return data, mime, width, height
