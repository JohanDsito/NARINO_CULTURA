# MO-COMP-01 — compatibilidad con la versión mínima de Android (7.0, API 24) — 2026-12-01

Emulador `api24` (Pixel 5, `system-images;android-24;google_apis;x86_64`), creado en este equipo con `sdkmanager` y
`avdmanager`. El `minSdk` real de la app es 24 (Flutter 3.44).

| Paso del caso | Resultado |
|---|---|
| Instalar el APK de publicación 1.8.1 (`adb install narino-cultura-1.8.1.apk`) | `Success`, versionName 1.8.1 |
| Abrir sin crash | Abre en el login (`api24_login.png`; árbol de accesibilidad `arbol_login.xml`) |
| Conexión con producción (HTTPS) en Android 7.0 | Un login con credenciales falsas contra producción responde «Correo o contraseña incorrectos…» (`api24_login_produccion.png`). Llega la respuesta 401 del backend, así que la cadena de certificados (ISRG Root X1, que la app instala para Android < 7.1.1) funciona en API 24 |
| Login real, catálogo, detalle y perfil | **No ejecutado en API 24.** La instalación del APK de prueba de MO-IN se quedó trabada en el emulador y, por indicación de la persona, las pruebas móviles siguieron en el teléfono real. No hay cuenta de prueba en producción para hacerlo con el APK publicado |

**Resultado: PARCIAL.** Verificado en Android 7.0: instalación, apertura y conexión segura con producción. Los flujos
con sesión quedan comprobados en Android 17 (MO-COMP-02 y MO-IN 16/16), no en Android 7.0.
