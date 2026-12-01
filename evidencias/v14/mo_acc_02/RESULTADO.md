# MO-ACC-02 — navegación con lector de pantalla (TalkBack) — 2026-11-30, ELI-NX9 (Android 17)

**Método automatizado.** TalkBack está instalado en el teléfono (`com.google.android.marvin.talkback`). Activarlo por
`adb` cambia la configuración del teléfono de Valery y sus anuncios hablados no se pueden capturar con confianza, así que
se auditó **lo que TalkBack lee**, el árbol de accesibilidad:
- una prueba deja la app quieta en Inicio, Catálogo y el detalle de una obra (`mo_acc_02_arbol_test.dart`);
- el PC captura cada pantalla con `uiautomator dump` (`arbol_*.xml`) y un pantallazo (`pantalla_*.png`);
- se revisa que cada elemento tocable o enfocable tenga texto, `content-desc` o `hint`.

| Pantalla | Interactivos | Con nombre | Observaciones |
|---|---|---|---|
| Inicio | 19 | 17 | Los 2 sin nombre son contenedores (raíz y scroll), que TalkBack no anuncia como controles |
| Catálogo | 27 | 23 | 3 contenedores; el buscador se anuncia por su `hint` «Buscar obras, técnicas o artistas» |
| Detalle | 25 | 22 | **Hallazgo:** la imagen de la obra era un botón sin nombre («botón, sin etiqueta»), y el botón de zoom solo decía «Ver» |

Además se anuncian completos:
- la barra de pestañas: Inicio, Catálogo, Tienda, Subastas, Eventos y Perfil;
- Carrito, Notificaciones, Asistente IA y el cambio de tema;
- cada obra, por ejemplo «Santuario de Las Lajas E2E, de Ana Barniz E2e, $500.000, En subasta»;
- cada corazón, como interruptor «Agregar a favoritos»;
- Volver, Compartir e «Ir a subastas».

**Arreglo del hallazgo** (PR de C, rama `fix/mobile-accesibilidad-detalle`): la imagen se anuncia «Imagen de «título»», y
««título» no tiene imágenes» si no tiene. El botón de zoom se anuncia «Ver la imagen en pantalla completa», con su
acción de doble toque. Las pruebas de widget fijan las dos etiquetas.

## Ampliación a las demás pantallas (V-0018, 2026-12-01)

Mismo método, en el mismo teléfono, sobre las 10 pantallas que faltaban:

| Pantalla | Interactivos | Sin nombre (sin contar contenedores) |
|---|---|---|
| Login | 14 | 0 |
| Registro | 21 | 0 |
| Tienda | 27 | 0 |
| Carrito | 15 | 0 |
| Subastas | 12 | 0 |
| Sala de subasta | 20 | 0 |
| Eventos | 50 | 0 |
| Detalle de evento | 17 | 0 |
| Perfil | 23 | 0 |
| Notificaciones | 10 | 0 |

Tampoco hay etiquetas ambiguas («Ver», «Más», «OK»…) en ninguna de las 13 pantallas.

**Resultado: PASA en las 13 pantallas principales.** El único hallazgo fue el del detalle de obra, ya fusionado en
**#341**. Falta la confirmación de 5 minutos de Valery con TalkBack real.
