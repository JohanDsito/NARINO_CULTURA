"""Filtros del directorio de artistas (V-0034): se combinan entre sí, con `?search=` y con `?ordering=`.

Un valor que no existe devuelve la lista vacía; `endorsed` que no es un booleano responde 400 con su campo."""
import django_filters
from django.db.models import Exists, OuterRef
from rest_framework.exceptions import ValidationError

from apps.artists.models import ArtistProfile, ArtistService


class ArtistProfileFilter(django_filters.FilterSet):
    discipline = django_filters.CharFilter(field_name="discipline", lookup_expr="iexact")
    city = django_filters.CharFilter(field_name="city", lookup_expr="iexact")
    # Oficio (RF42): con Exists, un artista con varios oficios sale una vez y los contadores no se inflan
    service = django_filters.CharFilter(method="filter_service")
    # Solo «true» o «false»: con otro valor django-filter no filtraría y la lista saldría completa sin avisar
    endorsed = django_filters.CharFilter(method="filter_endorsed")

    class Meta:
        model = ArtistProfile
        fields = ("discipline", "city", "service", "endorsed")

    def filter_endorsed(self, queryset, name, value):
        valores = {"true": True, "false": False}
        if value.lower() not in valores:
            raise ValidationError({"endorsed": "Usa true o false."})
        return queryset.filter(is_endorsed=valores[value.lower()])

    def filter_service(self, queryset, name, value):
        return queryset.filter(Exists(ArtistService.objects.filter(artist=OuterRef("pk"), name__iexact=value)))
