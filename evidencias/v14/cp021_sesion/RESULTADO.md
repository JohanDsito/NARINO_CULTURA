# CP-W3C-021 con sesión iniciada (código 1.8.3, local) — 2026-12-01

**Cómo se midió.**
- `w3c_sesion.cjs` inicia sesión como comprador, artista y administrador de `seed_demo` y renderiza con Playwright 21 páginas que piden sesión. Solo navega, no escribe nada. El HTML queda en `html/`.
- `revalidar_curl.sh` lo valida en el Nu HTML Checker del W3C. Va con curl porque el validador público rechazó las solicitudes del fetch de Node durante la corrida. Las respuestas están en `nu/` y el resumen en `cp021_con_sesion.json`.

**Resultado.**
- **Todas las páginas (21 de 21):** 3 «CSS: Parse Error» dentro del `<style>` que inyecta la librería `sonner` (los avisos). No son nuestros: son los mismos que ya se vieron en las páginas públicas.
- **El `<main>` anidado que tenían antes estas páginas ya no aparece.**
- **Errores nuestros (9 páginas).** No se arreglan hoy, porque el código está congelado (V-0019):

| Error | Páginas |
|---|---|
| Un `h3` sigue a un `h1`: salta un nivel de título | `/admin/dashboard`, `/dashboard`, `/dashboard/analytics`, `/dashboard/artworks/new`, `/dashboard/events/new`, `/dashboard/profile` y `/dashboard/sales` |
| `role="tab"` sin su `role="tabpanel"` | `/auctions/history` y `/notifications` |

**Las otras 12 páginas** no tienen errores nuestros:
- comprador: `/orders`, `/favorites` y `/profile`;
- artista: `/dashboard/artworks`, `/dashboard/portfolio` y `/auctions/new`;
- administrador: `/admin/users`, `/admin/artworks`, `/admin/notifications`, `/admin/events`, `/admin/auctions` y `/admin/transactions`.

**CP-W3C-024 (CSS): sigue sin ser concluyente.** El validador CSS del W3C no entiende `color-mix()`. Para hacerlo concluyente haría falta una de dos cosas:
- un CSS de respaldo generado en la build, lo que agrega una dependencia y requiere el OK de Valery;
- otro validador que entienda CSS Color 5.

Hoy queda documentado así, sin cambios.
