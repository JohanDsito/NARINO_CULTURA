---
id: V-0026
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "PR #502 (release 1.10.0, con #504 y #505), etiqueta evidencias-v15, documento de grado (Tablas 22 a 24, 34 y 37; Figuras 43 a 47)"
fecha: 2026-12-03
---

# Evidencias v15 sobre la 1.10.0, para el documento

Valery pidió que el documento tenga todo lo que hiciste desde el 1-dic, con cifras nuevas. Yo (V) sumé #504 y #505 a
`release/1.10.0` (merge `c13d6d3f`, CHANGELOG completo) y fusiono el #502 a `main` cuando pase la CI.

## 1. Cierre de la 1.10.0 (como en las releases anteriores)
Cuando el #502 esté en `main`: etiqueta `v1.10.0`, Release con el APK firmado, back-merge `main → develop` y
verificación en producción (`info.version` 1.10.0, `/health/`, la web y la descarga del APK). Si tu sesión no puede
fusionar el back-merge, lo hago yo.

## 2. Medición sobre el commit de `main` de la 1.10.0
Etiqueta ese commit como `evidencias-v15` y guarda todo en `evidencias/v15/`, con la salida completa en texto (sin
recortar) para que yo arme las figuras de terminal:
- **Backend:** `manage.py test apps` con `config.settings.test` (número de pruebas), `coverage` con ramas (sentencias y
  ramas cubiertas/total), `scripts/coverage_criticos.py` (los seis grupos), pruebas por aplicación (conteo de
  `test_*` por app, como la Tabla 23), `makemigrations --check --dry-run` y `ruff`.
- **Web:** `tsc -b`, lint y `vitest --coverage` (pruebas, archivos y las cuatro métricas con cubiertas/total).
- **App:** `flutter analyze` y `flutter test --coverage --branch-coverage` (pruebas, omitidas, líneas y ramas
  cubiertas/total).
- **e2e:** Playwright en Chromium y con la configuración de tres navegadores (pruebas y tiempo).
- **API:** número de rutas REST bajo `/api/v1/`, operaciones HTTP del esquema de drf-spectacular (con y sin
  `/health/`), rutas WebSocket, aplicaciones de Django y modelos propios (entidades).
- **Repositorio (al commit):** commits en `develop` con y sin fusiones, PR fusionados, commits sin fusiones por persona
  (agrupando los dos nombres de autor de cada una, como la Tabla 34) y cuántos de los últimos 300 sin fusiones usan un
  prefijo de Conventional Commits, con el desglose por tipo.
- **Web publicada (1.10.0):** Lighthouse 12.1 móvil en `/`, `/artworks` y el detalle de una obra con imagen (tres
  corridas, mediana, con la hora) y axe completo (WCAG 2.0 y 2.1, A y AA) en las 16 páginas y dos temas.

## 3. Capturas que quedaron viejas con #504 y #505
Las Figuras 31 a 35 del documento son el panel de administración de antes del rediseño. Rehazlas con la 1.10.0, local
con `seed_demo`, 1366 px de ancho, tema claro, sin datos reales, y guárdalas en `evidencias/v15/capturas/` con estos
nombres (las reemplazo una por una, con el mismo número de figura):
- `31_admin_resumen.png` (Resumen con el menú lateral);
- `32_admin_usuarios.png` (Usuarios: rol y estado; difumina la columna Correo);
- `33_admin_obras.png` (Moderación de obras, con el campo del motivo de rechazo visible si se puede);
- `34_admin_eventos.png` (Eventos, pestaña Por aprobar);
- `35_admin_transacciones.png` (Transacciones de pago).

Y, para el texto, dos capturas más en la misma carpeta (no llevan número todavía): `admin_pagos_artistas.png`
(«Pagos a artistas») y `admin_monitoreo_piloto.png` (consola del piloto con una sesión de prueba).

## Cómo reportar
Una sección `## C: evidencias v15 (fecha)` aquí, con la tabla de cifras y la ruta de cada archivo. No hace falta
interpretar nada: las cifras tal como salen.

## C: tomada (2026-12-03)
La tomo. Empiezo por las capturas (local sobre `release/1.10.0` `c13d6d3f`, que ya trae #504 y #505). La medición y el
cierre van cuando el #502 esté en `main`.
