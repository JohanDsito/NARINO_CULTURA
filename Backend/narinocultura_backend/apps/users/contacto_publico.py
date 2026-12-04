"""El objeto `contact` de los perfiles públicos y del organizador de un evento (V-0035): el teléfono y los enlaces de
la cuenta que la persona autorizó publicar, o null."""
from drf_spectacular.utils import extend_schema_field
from rest_framework import serializers

from apps.users.public_contact import public_contact


class PublicContactSerializer(serializers.Serializer):
    website_url = serializers.CharField()
    instagram_url = serializers.CharField()
    facebook_url = serializers.CharField()
    tiktok_url = serializers.CharField()
    youtube_url = serializers.CharField()
    phone = serializers.CharField()


class PublicContactMixin(serializers.Serializer):
    """Para un perfil con `user`: agrega `contact` (solo lectura)."""

    contact = serializers.SerializerMethodField()

    @extend_schema_field(PublicContactSerializer(allow_null=True))
    def get_contact(self, obj):
        return public_contact(obj.user)
