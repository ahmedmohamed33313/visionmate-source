from django.contrib.auth.password_validation import validate_password
from rest_framework import serializers

from .models import EmergencyContact, User, UserSettings


class UserSerializer(serializers.ModelSerializer):
    class Meta:
        model = User
        fields = ("id", "email", "full_name", "phone", "date_joined")
        read_only_fields = ("id", "email", "date_joined")


class RegisterSerializer(serializers.ModelSerializer):
    password = serializers.CharField(write_only=True, validators=[validate_password])
    password_confirm = serializers.CharField(write_only=True)

    class Meta:
        model = User
        fields = ("email", "password", "password_confirm", "full_name", "phone")
        extra_kwargs = {"full_name": {"required": False}, "phone": {"required": False}}

    def validate_email(self, value):
        if User.objects.filter(email=value.lower()).exists():
            raise serializers.ValidationError("An account with this email already exists.")
        return value.lower()

    def validate(self, attrs):
        if attrs["password"] != attrs.pop("password_confirm"):
            raise serializers.ValidationError({"password_confirm": "The two passwords do not match."})
        return attrs

    def create(self, validated_data):
        password = validated_data.pop("password")
        user = User.objects.create_user(password=password, **validated_data)
        UserSettings.objects.create(user=user)
        EmergencyContact.objects.create(user=user)
        return user


class SettingsSerializer(serializers.ModelSerializer):
    class Meta:
        model = UserSettings
        fields = (
            "language",
            "detail_level",
            "speech_rate",
            "auto_speak_results",
            "announce_screens",
            "high_contrast",
            "large_text",
            "save_images",
            "updated_at",
        )
        read_only_fields = ("updated_at",)

    def validate_speech_rate(self, value):
        if not 0.1 <= value <= 1.0:
            raise serializers.ValidationError("Speech rate must be between 0.1 and 1.0.")
        return value


class EmergencyContactSerializer(serializers.ModelSerializer):
    class Meta:
        model = EmergencyContact
        fields = ("name", "phone", "relationship", "notify_on_failure", "notes", "updated_at")
        read_only_fields = ("updated_at",)
