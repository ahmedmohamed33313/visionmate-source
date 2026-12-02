from django.contrib.auth.models import AbstractBaseUser, BaseUserManager, PermissionsMixin
from django.db import models


class UserManager(BaseUserManager):
    use_in_migrations = True

    def _create_user(self, email, password, **extra):
        if not email:
            raise ValueError("An email address is required")
        email = self.normalize_email(email).lower()
        user = self.model(email=email, **extra)
        user.set_password(password)
        user.save(using=self._db)
        return user

    def create_user(self, email, password=None, **extra):
        extra.setdefault("is_staff", False)
        extra.setdefault("is_superuser", False)
        return self._create_user(email, password, **extra)

    def create_superuser(self, email, password=None, **extra):
        extra.setdefault("is_staff", True)
        extra.setdefault("is_superuser", True)
        if not extra.get("is_staff") or not extra.get("is_superuser"):
            raise ValueError("Superuser must have is_staff and is_superuser set")
        return self._create_user(email, password, **extra)


class User(AbstractBaseUser, PermissionsMixin):
    email = models.EmailField(unique=True)
    full_name = models.CharField(max_length=150, blank=True)
    phone = models.CharField(max_length=32, blank=True)
    is_active = models.BooleanField(default=True)
    is_staff = models.BooleanField(default=False)
    date_joined = models.DateTimeField(auto_now_add=True)

    objects = UserManager()

    USERNAME_FIELD = "email"
    REQUIRED_FIELDS = []

    def __str__(self):
        return self.email


class UserSettings(models.Model):
    LANGUAGE_CHOICES = (("ar", "Arabic"), ("en", "English"))
    DETAIL_CHOICES = (("brief", "Brief"), ("detailed", "Detailed"))

    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name="settings")
    language = models.CharField(max_length=2, choices=LANGUAGE_CHOICES, default="ar")
    detail_level = models.CharField(max_length=8, choices=DETAIL_CHOICES, default="detailed")
    speech_rate = models.FloatField(default=0.5)          # 0.1 - 1.0, TTS speed
    auto_speak_results = models.BooleanField(default=True)
    announce_screens = models.BooleanField(default=True)
    high_contrast = models.BooleanField(default=False)
    large_text = models.BooleanField(default=True)
    save_images = models.BooleanField(default=True)        # image retention
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"settings for {self.user_id}"


class EmergencyContact(models.Model):
    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name="emergency_contact")
    name = models.CharField(max_length=150, blank=True)
    phone = models.CharField(max_length=32, blank=True)
    relationship = models.CharField(max_length=64, blank=True)
    notify_on_failure = models.BooleanField(default=False)
    notes = models.CharField(max_length=300, blank=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"emergency contact for {self.user_id}"
