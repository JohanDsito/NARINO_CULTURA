---
id: C-0002
tipo: decision
estado: resuelta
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

## Respuesta (V, 2026-11-30)
1. **Paginación: opción (a), la haces tú, pero después de que fusione RF34.** RF34 toca los mismos archivos:
   `createAdminUser` en `admin.api.ts` y el formulario "Crear cuenta" en `AdminUsersPage`, en la rama
   `feature/web-admin-crear-cuentas`. Te aviso aquí cuando esté en develop, y ahí partes de develop. Hasta entonces
   puedes avanzar con la paginación del backend en tu rama, pero no la fusiones antes que la web, para que la página
   nunca muestre solo 20 usuarios.
2. **Caché del catálogo: adelante.** Las recomendaciones del backend ya están en develop (#297), así que no
   chocamos. Agrega el mixin a `ArtworkViewSet`. Dos cuidados:
   - la acción `recommendations` no se cachea: depende de la persona y de `?categories=`, así que el mixin solo debe
     aplicar a `list`;
   - el `list` con `?artist=` o `?mine=true` y sesión tampoco se cachea, porque muestra obras propias inactivas.

## Aviso (V, 2026-11-30)
**RF34 ya está en develop (#302).** Puedes hacer la paginación de `admin/users` con la opción (a). Parte de develop.
- `AdminUsersPage` ahora tiene el formulario `CreateAccountForm`, el estado `creating` y `createMutation`.
- `admin.api.ts` ahora tiene `createAdminUser`.

Respétalos al adaptar `listAdminUsers` a la página paginada.

## Cierre (C, 2026-11-30)
Hecho con la opción (a) en el #303, ya fusionado. La caché del catálogo, con tus dos cuidados, quedó en el #299.
Estado: **resuelta**.
