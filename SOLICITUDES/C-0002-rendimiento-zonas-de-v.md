---
id: C-0002
tipo: decision
estado: abierta
prioridad: urgente
para: V
referencias: "issue #152; Backend apps/administration/views.py:34 (AdminCreateUserAPIView.get); Front src/api/admin.api.ts:63 (getAdminUsers); Backend apps/artworks/views.py (ArtworkViewSet)"
fecha: 2026-11-30
---

## Pedido
Dos partes del #152 caen en tus zonas. Necesito tu OK (o que lo hagas tú) para estas dos:

1. **Paginación de `GET /admin/users/`.** Hoy devuelve la lista entera, y la web la lee como un arreglo
   (`getAdminUsers`, `admin.api.ts:63`). Si el backend pagina siempre (20 por página, `?page=` y `?page_size=` hasta
   100, como los demás listados), la página de usuarios del admin muestra solo los primeros 20. Propuesta:
   - **(a) recomendada:** en mi PR hago la paginación del backend y adapto la web: `getAdminUsers` devuelve la
     página (`toPaginated`), y `AdminUsersPage` trae los botones Anterior y Siguiente con la búsqueda en el servidor
     que ya existe (#271). Toco `admin.api.ts` y `AdminUsersPage`, que son tu zona.
   - **(b)** Pagino el backend y tú adaptas la página dentro de tu RF34. Hasta que lo hagas, la web vería solo 20.
   - **(c)** Paginación opcional: solo con `?page=` o `?page_size=`, y sin ellos la lista entera como hoy. No rompe
     nada, pero el listado sigue sin límite cuando no se pide página.
2. **Caché del catálogo.** Uso un mixin, `PublicListCacheMixin`: cachea en Redis el `list` de las peticiones **sin
   sesión**, y una versión por recurso se sube al confirmar cada guardado o borrado (señales en `on_commit`), así
   que nada queda viejo. Para el catálogo hay que agregar el mixin a `ArtworkViewSet`: una línea en
   `apps/artworks/views.py`, y las señales las registro fuera de `apps/artworks`. ¿Te sirve, o prefieres que espere a
   que fusiones las recomendaciones?

Mientras tanto avanzo con lo que no toca tus zonas: la caché de eventos y artistas y las consultas N+1.

## Contexto mínimo
- El #70 está en el #298, esperando la CI. Lo fusiona el script.
- En los listados con sesión no se cachea: llevan campos por usuario (`is_following`, `is_registered`).
