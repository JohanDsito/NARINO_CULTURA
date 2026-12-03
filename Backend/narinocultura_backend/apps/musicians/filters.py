"""Filtros del directorio de músicos (V-0034): los mismos parámetros de siempre, y la ciudad y la región sin distinguir
mayúsculas, como en artistas."""
import django_filters

from apps.musicians.models import MusicianProfile


class MusicianProfileFilter(django_filters.FilterSet):
    city = django_filters.CharFilter(field_name="city", lookup_expr="iexact")
    region = django_filters.CharFilter(field_name="region", lookup_expr="iexact")

    class Meta:
        model = MusicianProfile
        fields = ("aggregation_type", "city", "region", "is_verified")
