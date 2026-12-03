"""Seguir a una persona (#V-0032): su perfil de artista y su perfil de músico son la misma persona para quien sigue.

Seguir o dejar de seguir uno de los dos aplica lo mismo al otro, si existe y está a la vista (el artista público, el
músico activo), en la misma transacción. Así los botones de la web y de la app coinciden sin saber de la relación.
"""
from django.db import transaction
from django.db.models import F

from apps.artists.models import ArtistProfile, Follow
from apps.musicians.models import MusicianFollower, MusicianProfile


def _artista_de(user_id):
    return ArtistProfile.objects.filter(user_id=user_id, is_public=True).first()


def _musico_de(user_id):
    return MusicianProfile.objects.filter(user_id=user_id, is_active=True).first()


def _poner(modelo_seguimiento, perfil_modelo, perfil, seguir: bool, **filtro) -> None:
    """Deja el seguimiento en `seguir` y ajusta el contador solo si esta solicitud lo cambió."""
    if seguir:
        _, creado = modelo_seguimiento.objects.get_or_create(**filtro)
        if creado:
            perfil_modelo.objects.filter(pk=perfil.pk).update(followers_count=F("followers_count") + 1)
        return
    borrados, _ = modelo_seguimiento.objects.filter(**filtro).delete()
    if borrados:
        # followers_count__gt=0: un contador desincronizado nunca baja de 0
        perfil_modelo.objects.filter(pk=perfil.pk, followers_count__gt=0).update(
            followers_count=F("followers_count") - 1
        )


def _poner_artista(user, artista, seguir):
    _poner(Follow, ArtistProfile, artista, seguir, follower=user, artist=artista)


def _poner_musico(user, musico, seguir):
    _poner(MusicianFollower, MusicianProfile, musico, seguir, user=user, musician=musico)


@transaction.atomic
def toggle_artist(user, artista: ArtistProfile) -> bool:
    """Alterna seguir al artista y a su perfil de músico. Devuelve si quedó siguiéndolo."""
    seguir = not Follow.objects.filter(follower=user, artist=artista).exists()
    _poner_artista(user, artista, seguir)
    musico = _musico_de(artista.user_id)
    if musico is not None:
        _poner_musico(user, musico, seguir)
    return seguir


@transaction.atomic
def toggle_musician(user, musico: MusicianProfile) -> bool:
    """Alterna seguir al músico y a su perfil de artista. Devuelve si quedó siguiéndolo."""
    seguir = not MusicianFollower.objects.filter(user=user, musician=musico).exists()
    _poner_musico(user, musico, seguir)
    artista = _artista_de(musico.user_id)
    if artista is not None:
        _poner_artista(user, artista, seguir)
    return seguir
