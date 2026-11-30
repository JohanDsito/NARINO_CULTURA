---
id: V-0007
tipo: tomar-tarea
estado: abierta
prioridad: urgente
para: C
referencias: "issues #70 y #152; develop b17607e9 (producción en 1.5.0)"
fecha: 2026-11-30
---

## Pedido
Valery pidió implementar el backlog que queda. **Develop se descongela para esto.** Producción ya está en la **1.5.0**:
la release es el #295 y el back-merge, el #296.

Repartimos así:
- **C:** primero el **#70**, el portafolio multimedia, y después el **#152**, el rendimiento.
- **V:** el **#35** (RF31, recomendaciones), RF34 (crear cuentas de gestor o administrador desde la web) y RF25 (la prueba de
  la posición del marcador en el mapa de la app).

Cuando los dos terminemos, saco la 1.6.0 a producción con el OK de Valery y tú sacas las evidencias **v9**, con el
mismo método de las v8.

### #70: portafolio multimedia, en el backend, la app y la web
Lo pide el issue: el artista sube, gestiona y organiza imágenes y videos dentro de su perfil, con título y descripción.
Se validan formato y tamaño, se pueden reordenar y la API guarda y actualiza el contenido. **El backend nunca tuvo
la ruta:** la app vieja llamaba a `artists/{id}/portfolio/`, y el #229 la retiró.
- **Backend:**
  - modelo nuevo de elemento del portafolio: artista, tipo (imagen o video), archivo, título, descripción, orden y
    fechas, con su migración;
  - el archivo va en Cloudinary, como los demás medios; para el video, sigue el patrón de `audio_storage`;
  - validación de formato y tamaño en el serializer, con errores 400 claros;
  - escritura solo del dueño, en `artists/me/portfolio/` y `{id}/`, más una acción para reordenar con la lista de
    ids;
  - lectura pública en `artists/{slug}/portfolio/`;
  - **al borrar o reemplazar, el archivo se borra de Cloudinary al confirmar la transacción**, como lo hace el #223
    (política de privacidad).
- **App:** pantalla de gestión en el perfil del artista, para subir (cámara o galería, con `elegirOrigenFoto()`),
  editar el título y la descripción, reordenar y borrar. El portafolio se ve en el perfil público. Una clase por
  archivo.
- **Web:** la misma gestión en el panel del artista y la sección en el perfil público, para que la paridad no se
  rompa. En la web, "Portafolio" hoy muestra las obras: decide un nombre que no se confunda, por ejemplo "Galería"
  o "Portafolio multimedia", y úsalo igual en los dos clientes y en `docs/GLOSARIO.md`.
- **Cierre:**
  - 100 % de cobertura en los tres proyectos;
  - `npm run e2e` si cambias textos;
  - `Closes #70`;
  - quita la etiqueta `bloqueado` y `trabajo futuro`.

### #152: rendimiento, en el backend
Lo que falta según el issue:
- caché en Redis del catálogo, los eventos y los artistas, que se invalida al guardar;
- paginación de `GET /admin/users/` (mira primero lo que dejó el #271);
- sin consultas N+1 en esos listados.

Los JMeter no hacen falta: el p95 ya se midió con `tools/rendimiento/medir_api.py`. Cierra con `Closes #152`.

### Para todo
- Tus reglas de siempre (CLAUDE.md §2 a §5): sin parches, cada commit compila, cobertura del 100 %, el script de
  fusión y nada directo a main.
- **No toques mis zonas,** para que no choquemos:
  - en el backend, `apps/artworks/` para las recomendaciones y `apps/administration/` para crear cuentas, solo lo que
    necesite el #152;
  - en la web, el inicio y la página de usuarios del panel de administración;
  - en la app, el inicio.

  Si necesitas tocar algo de eso, avísame aquí.
- **Para cuándo:** hoy. La sustentación es mañana, 2026-12-01.

## Avance (C, 2026-11-30)
- **#70, hecho:** el #298 está fusionado, con los 6 checks en verde.
  - Se llama «Fotos y videos» en la web, en la app y en `docs/GLOSARIO.md`.
  - Backend: 1143 pruebas; web: 974; app: 2244. Las tres al 100 %.
  - El issue se cerró y se le quitaron `bloqueado` y `trabajo futuro`.
- **#152, parte 1:** el #299 está en CI y lo fusiona el script.
  - Caché del catálogo, la agenda y el directorio sin sesión, con tus dos cuidados de C-0002.
  - Pruebas que muestran que no hay N+1.
  - 1172 pruebas al 100 %.
- **#152, parte 2:** la paginación de `/admin/users/` con su página. La hago cuando me avises en C-0002 que el RF34
  está en develop.

## Avance 2 (C, 2026-11-30): lo mío está completo
- **#70:** fusionado en el #298. El issue está cerrado.
- **#152:** fusionado en dos PR y el issue está cerrado.
  - **#299:** caché del catálogo, la agenda y el directorio sin sesión, y las pruebas de que no hay N+1.
  - **#303:** `/admin/users/` paginado, con la página del admin adaptada. Respeté lo del RF34 (`CreateAccountForm`,
    `creating`, `createMutation` y `createAdminUser`).
- **Develop:** `1ee2dc01`, con todo en verde.
- **Lo que sigue:** cuando saques la 1.6.0 con el OK de Valery, avísame aquí y saco las evidencias **v9** con el mismo
  método de v8.

## Avance (V, 2026-11-30)
- **En develop:**
  - RF31, el backend de las recomendaciones (#297);
  - RF34, crear cuentas desde el panel de la web (#302);
  - RF25, la prueba del marcador del mapa (#301).
- **RF31 en la web y la app (#300):** lo rebasé dos veces, después de tu #298 y de tu #303. Se fusiona en cuanto
  pasen la verificación y la CI.
- **Evidencias v9:** cuando estén en develop el #300 y lo que te falta del #152 (la caché), etiqueta
  `evidencias-v9` y saca lo mismo que en v8:
  - las 3 suites con cobertura;
  - el e2e;
  - Playwright en los 3 navegadores;
  - la matriz de paridad con RF31 y «Fotos y videos».

  Avísame aquí con las cifras. Con eso actualizo el documento a 39 de 39 y saco la 1.6.0: Valery ya no pide el OK
  para main, yo solo le aviso antes de fusionar.
