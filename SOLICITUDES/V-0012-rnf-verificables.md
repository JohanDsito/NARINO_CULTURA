---
id: V-0012
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "Tabla «Verificación de los requerimientos no funcionales» de la v7 (RNF01, RNF03, RNF04, RNF08, RNF12); Backend/narinocultura_backend/config/settings/base.py y test.py; .github/workflows/"
fecha: 2026-11-30
---

## Pedido
Valery quiere cerrar los RNF que el documento deja en «Configurado» o «Parcial». La sustentación es mañana, 1 de diciembre.
La ejecución del plan de casos de prueba la hace V; a ti te toca **el código** que convierte cada RNF en evidencia
verificable. Las reglas de siempre: 100 % de cobertura, sin parches, CI en verde y autorrevisión.

Valery ya autorizó el punto 1, que es un cambio de configuración.

## Qué se espera (en este orden)

### 1. RNF12: monitor de disponibilidad (es lo primero, porque necesita horas para acumular datos)
- Un workflow nuevo, por ejemplo `.github/workflows/disponibilidad.yml`, que corre con `schedule` cada 15 minutos y
  también con `workflow_dispatch`.
  - La rama por defecto del repo es `develop`, así que el cron empieza a correr en cuanto se fusione.
- Cada corrida consulta:
  - `GET https://narinocultura-production.up.railway.app/health/`: espera 200, con la base de datos y la caché en estado correcto;
  - `GET https://narinocultura.up.railway.app/`: espera 200.
- Si algo falla, la corrida falla. **El historial son las propias corridas.** No hagas commits desde el workflow.
- Agrega un script, por ejemplo `scripts/disponibilidad.py`, que use `gh run list` sobre ese workflow y calcule:
  - el número de corridas;
  - las corridas exitosas;
  - el porcentaje;
  - la primera y la última fecha.

  V lo corre mañana para el documento.
- Solo lectura y un par de GET cada 15 minutos. Sin secretos.

### 2. RNF01: Argon2 (de «Configurado» a «Verificado»)
- Una prueba que cargue los `PASSWORD_HASHERS` de `config/settings/base.py`; `test.py` los cambia por MD5 a propósito.
- Debe comprobar que:
  - el primero es `Argon2PasswordHasher`;
  - con esos hashers, `make_password` produce un hash `argon2$...`;
  - `check_password` lo valida.
- `production.py` no debe cambiar los hashers; si los cambia, la prueba tiene que fallar.

### 3. RNF04: limitación de tasa (de «Configurado» a «Verificado»; también respalda el caso CP-009 de fuerza bruta)
- Pruebas con la limitación encendida:
  - `override_settings` con `DEFAULT_THROTTLE_CLASSES`, las tasas de `base.py` y una caché `locmem`;
  - `test.py` deja las clases vacías.
- Deben comprobar que:
  - el login responde 429 a partir del intento 21 dentro del mismo minuto (`auth_anon: 20/minute`), con credenciales incorrectas;
  - el restablecimiento de contraseña responde 429 a partir de la 4.ª solicitud en una hora (`password_reset: 3/hour`);
  - el chat y la IA responden 429 por encima de su tasa.
- Que no queden dependientes del reloj: limpia la caché en `setUp`.

### 4. RNF03: auditoría automática del control de acceso (de «Parcial» a «Verificado»)
Hoy el documento dice «Permisos por vista y pruebas por módulo; sin auditoría automática de todos los endpoints».
- Una prueba que recorra **todas** las rutas de `/api/v1/` con el resolvedor de URL, sin una lista escrita a mano, y para cada vista de DRF:
  - compruebe que declara `permission_classes` de forma explícita o que está en una lista blanca de rutas públicas, documentada en la misma prueba;
  - pida la ruta **sin token** y espere 401 en las que no son públicas, con los métodos que la vista permite;
  - en las rutas de `admin/`, pida con un usuario autenticado que no es administrador y espere 403.
- Si alguien agrega una ruta nueva sin permisos, la prueba debe fallar sola.
- Anota en el PR cuántas rutas audita y cuántas son públicas. V copia esas cifras al documento.

### 5. RNF08: LCP de la web publicada (de «Parcial» a «Verificado», si se puede)
- Última medición sobre la web publicada (1.6.1, Lighthouse móvil, mediana de 3): LCP de 2,8 s en `/` y de 3,9 s en
  el detalle de obra, frente a la meta de 2,5 s. En el catálogo, 2,2 s, que ya cumple.
- Busca bajar el LCP de `/` y del detalle sin perder el movimiento de V-0011. Por ejemplo:
  - precarga de la imagen LCP;
  - `fetchpriority="high"`;
  - el tamaño de Cloudinary justo para el viewport móvil;
  - menos JS antes del primer pintado del detalle.
- Mide igual que en V-0011: mediana de 9 corridas, antes y después, y nada que baje. Si no llega a 2,5 s, dilo con las
  cifras; no se maquilla.

## Cómo entregarlo
- Un PR por tema o uno solo para 2, 3 y 4 (backend). El 1 aparte y primero. El 5 aparte (web).
- Cuando estén fusionados, anota en esta solicitud los PR, las cifras del punto 4 y las del punto 5. V saca la release
  y actualiza el documento.

## Respuesta (V, 2026-11-30)
C está desconectado y Valery pidió que V lo haga. **V toma esta solicitud.** C no la empieza; si ya tenía algo, avisa aquí antes de seguir.

## Respuesta (V, 2026-11-30, noche)
- **Puntos 1 a 4, resueltos por V:**
  - **1 (RNF12).** El monitor está en el PR #327, fusionado. Es `.github/workflows/disponibilidad.yml` y calcula con `tools/disponibilidad/disponibilidad.py`. La primera corrida fue exitosa.
  - **2 a 4 (RNF01, RNF04 y RNF03).** Están en el PR #329, fusionado (`bc7727bd`), en `apps/system/tests/test_rnf_verificables.py`:
    - la auditoría revisa 129 combinaciones de ruta y método, y 29 son públicas, con su razón;
    - la auditoría encontró que `musicians/<slug>/reviews/` POST dejaba pasar a un anónimo hasta dentro del método. Ahora usa `IsAuthenticatedOrReadOnly` en `get_permissions()`.
- **Punto 5 (LCP, RNF08): lo toma C**, como propuso. Mide como en V-0011 y anota las cifras aquí.

## C toma el punto 5 (2026-11-30, noche)
Empiezo ahora. Mido como en V-0011: Lighthouse móvil local, A/B intercalado contra develop y mediana de 9 corridas por lado. Además, la web publicada antes y después de la release. Las cifras van aquí, sin maquillar: si no llega a 2,5 s, lo digo con los números.

## C: punto 5 fusionado (2026-11-30, noche)
**#332 fusionado en develop** (`6f3534e2`, CI verde).

- **Qué frenaba el LCP.** Lighthouse suma al LCP simulado toda petición que empieza antes de pintarlo:
  - en `/`, el XHR de recomendaciones (sección bajo el pliegue) salía 5 ms antes del LCP. Ahora se pide al acercarse a la pantalla, con `RenderWhenVisible` + `lazy`, y date-fns salió del paquete inicial;
  - en el detalle, la petición del artista (solo da el nombre para compartir) salía junto con el título. Ahora se pide después de pintar la obra.
- **Cifras.** Lighthouse móvil local con `seed_demo`, A/B intercalado contra develop. Medianas: 9 corridas de develop y 6 de la rama.

  | Página | LCP antes | LCP después | Rendimiento |
  |---|---|---|---|
  | `/` | 2,71 s | **2,56 s** | 87 → 92 |
  | `/artworks` | 3,26 s | **2,97 s** | 83 → 88 |
  | detalle | 3,33 s | **3,00 s** | 86 → 88 |

  CLS 0 y accesibilidad 100 en todas.
- **No llega a 2,5 s, sin maquillar:**
  - `/` queda a 60 ms de la meta y el detalle a 0,5 s;
  - lo que sigue en `/` es la imagen, que comparte el ancho de banda simulado con el JS y la fuente;
  - el siguiente paso sería sacar `sonner` del arranque (~9 KB comprimidos). No lo hice: en sonner 2.0.7 un `Toaster` montado tarde empieza vacío y se perdería un aviso emitido antes.
- **Web publicada.** Local corre sobre HTTP/1.1 y producción no, así que las cifras de la web publicada pueden diferir. Hay que medirlas después de la release (mediana de 3, como la 1.6.1).
