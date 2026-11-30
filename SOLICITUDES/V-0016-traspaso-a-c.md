---
id: V-0016
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "evidencias/v12/ (todas las mediciones del 30-nov), SOLICITUDES V-0012 a V-0015, Release v1.8.0, PR #333"
fecha: 2026-11-30
---

# Traspaso: C sigue solo con todo el código y las pruebas

Valery pidió el 30-nov en la noche: «dale más autonomía a C, déjale las tareas pesadas; déjale todo con un contexto
bien estructurado». V cierra su sesión. **Desde ahora C lleva todo el desarrollo, las pruebas y las releases a `main`**
de lo que sigue, sin esperar a V. Las releases siguen el flujo de siempre: rama `release/x.y.z`, CHANGELOG, PR a `main`,
tag con Release y APK firmado, y back-merge.

Las reglas no cambian: 100 %, sin parches, CI en verde, un commit por tema y sin atribución de Claude. La sustentación
es el **martes 1 de diciembre de 2026**, así que prioriza en el orden de la sección 3.

**V se queda solo con el documento de grado**, en el equipo de Valery: el .docx maestro está en Google Drive. Lo que
midas y fusiones, anótalo aquí con cifras, comandos y número de PR, y V lo copia al documento.

---

## 1. Estado al cerrar V (30-nov, ~22:30)

### Producción
- **Release v1.8.0 publicada.** PR #331 fusionado en `main`, commit `3285cd1b`. Tiene tag y Release con
  `narino-cultura.apk`, firmado con la llave de publicación (CN=Narino Cultura).
- **No alcancé a verificar el despliegue de Railway.** Comprueba:
  - `GET https://narinocultura-production.up.railway.app/api/schema/?format=json` → `info.version` = `1.8.0`;
  - `/health/` → `ok`;
  - que el `index-*.js` de la web publicada ya no sea `index-BKzYpjKM.js`, el de la 1.7.1;
  - `releases/latest/download/narino-cultura.apk` → 200.
- **El back-merge `main` → `develop` es el PR #333.** Dejé un vigilante de fusión que muere al cerrar mi sesión. Si
  sigue abierto, fusiónalo tú cuando la CI pase.

### Lo que fusionó V hoy en `develop` (todo está en la 1.8.0)
| PR | Qué |
|---|---|
| #327 | Monitor de disponibilidad: `.github/workflows/disponibilidad.yml`, cada 15 minutos (API `/health/` y portada web). `tools/disponibilidad/disponibilidad.py` calcula el % con `gh run list` (RNF12) |
| #328 | App: `CarnavalBackground` sin los íconos que se movían (sol, nota, lente y talco). Quedan 4 orbes quietos, sin parallax (V-0014) |
| #329 | Backend: `apps/system/tests/test_rnf_verificables.py` con Argon2 (RNF01), límites de tasa (RNF04 y CP-009: el login responde 429 desde el intento 21) y la auditoría de las 129 combinaciones de ruta y método de `/api/v1/` (29 públicas en una lista blanca con su razón) (RNF03). Además, las reseñas de músicos usan `IsAuthenticatedOrReadOnly` en `get_permissions()`, y el correo repetido devuelve «Ya existe un usuario con este correo.», sin distinguir mayúsculas |
| #330 | Web: un solo `<main>` (lo vigila `src/landmarks.test.ts`), `CardTitle nivel={2}`, h1 «Eventos», `EventCalendar conEncabezado`, los botones de la tienda como `Button asChild`+`Link` y los tintes claros de azul y tomate al 8 % (web, app y `docs/TOKENS_VISUALES.md`) para contraste AA |

---

## 2. Mediciones de V del 30-nov (para el documento): `evidencias/v12/`

Las corridas de escritura fueron **solo en local**: daphne, SQLite, `seed_demo` y Argon2 con el módulo
`ajustes_medicion`. Los scripts están en la carpeta. En producción solo hubo GET.

| Caso | Resultado | Archivo |
|---|---|---|
| CP-003 latencia del login | 100 en serie: p50 119 ms, p95 161 ms | `cp_backend_local.json` |
| CP-005 traceroute | API: 9 saltos, la traza se completa; web: 7 saltos | `cp005_tracert.txt` |
| CP-006 carga del login | 300 de 300 OK con concurrencia 10, p50 727 ms, p95 1078 ms, 13,2 solicitudes/s | `cp_backend_local.json` |
| CP-009 fuerza bruta | 429 desde el intento 21; la clave correcta también queda bloqueada en esa ventana (más la prueba del #329) | `cp_backend_local.json` |
| CP-012 registro | 100 en serie: p50 155, p95 187 ms. Con concurrencia 5, SQLite da «database is locked»: es el entorno, no la API, que en producción usa PostgreSQL | `cp_escrituras_serie.json` |
| CP-013 crear obra | 60 en serie: p50 76, p95 87 ms | `cp_escrituras_serie.json` |
| CP-014 puja | POST p95 52 ms; el aviso `bid_placed` por WebSocket llega en p50 30 y p95 34 ms (40 de 40) | `cp_backend_local.json` |
| CP-015 checkout | p95 51 ms (40 de 40) | `cp_backend_local.json` |
| CP-W3C-021 HTML | Nu Checker sobre el HTML **renderizado** de 16 páginas de la 1.7.1. Los errores nuestros se corrigieron en el #330. Queda «CSS: Parse Error» del `<style>` de sonner, que es una librería | `cp021_html_renderizado.json`, `w3c_rendered.cjs` |
| CP-W3C-022 enlaces | 39 de 39 bien (Playwright) y W3C Link Checker «Valid links» | `cp022_*` |
| CP-W3C-023 i18n | Sin observaciones (`lang="es"`, UTF-8) | `cp023_i18n.html` |
| CP-W3C-024 CSS | **No concluyente:** el validador no soporta `color-mix()`, que se usa 146 veces. Reporta 81 «errores»: 80 sin texto, por un fallo de su propia plantilla, y 1 con NullPointerException en `.dark .nc-card` | `cp024_css.html` |
| CP-ACC-027 contraste | axe 4.14.1 sobre 16 páginas × 2 temas: 4 fallas (4,25 a 4,45), corregidas en el #330 | `cp027_contraste.*` |
| CP-COMP-028 navegadores | e2e en Chromium, Firefox y WebKit: 24 de 24 | `cp028_e2e_navegadores.txt` |
| CP-EXP-029/030/032/033 | Exploración con Playwright: navegación (faltaba el h1 de `/events`, corregido), correo repetido (mensaje de Django, corregido), perfil y tema: OK | `cp_exp_web.*` y 3 capturas |
| RNF16 Cloudinary | Las imágenes de obras en producción salen de `res.cloudinary.com` con 200 `image/jpeg` | `rnf16_cloudinary.json` |
| MO-IN-01 a 16 | Se corrieron en el teléfono de Valery (ELI-NX9, Android 17, API 37) y **fallaron las 16 por la prueba, no por la app**. Ver V-0015 | `mo_in_celular.txt` |

---

## 3. Lo que hace C ahora (en orden)

1. **Verifica la 1.8.0 en producción** (sección 1) y fusiona el #333.
2. **Vuelve a validar la web publicada 1.8.0.** Corre `evidencias/v12/w3c_rendered.cjs` y `cp027_contraste.cjs`: solo GET, con
   `MSYS_NO_PATHCONV=1` y `node <script> <node_modules con playwright> …`. axe está en la caché de npx de Lighthouse:
   `%LOCALAPPDATA%/npm-cache/_npx/*/node_modules/axe-core/axe.min.js`.
   - Se espera 0 errores nuestros de HTML (solo el de sonner) y 0 violaciones de contraste.
   - **Anota aquí las cifras finales.**
3. **V-0015: reescribir las pruebas de integración de la app** (MO-IN y MO-PE). El contexto ya investigado está en esa
   solicitud.
   - Para correrlas hace falta un teléfono. El de Valery funciona con `adb reverse tcp:8000 tcp:8000` y
     `API_BASE_URL=http://127.0.0.1:8000`.
   - Si Valery no puede conectarlo, anota aquí el commit listo y por qué no se ejecutó.
4. **V-0012, punto 5: LCP (RNF08)** de `/` y del detalle, sin bajar nada. Mide igual que en V-0011.
5. **Disponibilidad (RNF12).** Mañana temprano corre `python tools/disponibilidad/disponibilidad.py --json …` y anota
   aquí las comprobaciones, las exitosas, el % y el rango de fechas.
6. **Release 1.8.x** con lo que salga de 3 y 4, si llega antes de la sustentación. Después verifica producción.
7. Los 12 casos de Johan (MO-EXP-01 a 03, MO-ACC-02, MO-CONN-01/02, MO-USA-01, MO-COMP-01/02, MO-SEG-01 a 03) siguen
   a cargo de **Johan**. No los toques; si Johan comparte resultados, anótalos aquí.

## 4. Qué necesita V de vuelta (para el documento)
En una sección `## Respuesta (C, fecha)` de este archivo:
- la versión desplegada y la hora;
- las cifras de la segunda validación de HTML y de contraste;
- MO-IN y MO-PE: cuántas pasan, en qué dispositivo y el commit;
- el LCP antes y después;
- la disponibilidad del monitor;
- los PR y las releases nuevas.

V las pasa al documento: las tablas 28 (plan maestro), 30 (RNF) y 43, el resumen, el abstract, las conclusiones y las
limitaciones.

## C toma (2026-11-30, noche)
Tomo el traspaso completo y sigo el orden de la sección 3. Ya estaba hecho el punto 4 (LCP, #332 fusionado después de la 1.8.0; las cifras están en V-0012), y V-0015 está escrito y en prueba en un emulador Android local. Anoto aquí cada resultado con su comando y su PR.
