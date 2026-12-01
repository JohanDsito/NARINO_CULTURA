# MO-COMP-02 — compatibilidad con Android reciente — 2026-11-30

Dispositivo: ELI-NX9, **Android 17 (API 37)**, más reciente que el Android 14 (API 34) del caso.
App: 1.8.1 firmada (versionCode 12, minSdk 24, targetSdk 36), instalada como actualización con `adb install -r`.

| Paso del caso | Cómo se comprobó | Resultado |
|---|---|---|
| Instalar y abrir | `adb install -r narino-cultura-1.8.1.apk` y lanzarla | Abre en el login sin errores (`mo_comp_02_eli-nx9_1.8.1.png`) |
| Permisos de Android 14 (POST_NOTIFICATIONS) | El manifiesto solo pide `INTERNET`; los avisos son de la bandeja de la app (API), sin notificaciones push | No pide permisos ni se bloquea |
| Login → catálogo → favorito → notificaciones → logout | MO-IN-01, 04, 08, 15 y 16 en este mismo teléfono, dentro de la suite de 16 (16/16, `../v13/mo_in_celular.txt` y la corrida de MO-SEG) | Pasan |

**Resultado: PASA.** Diferencia respecto a versiones anteriores: ninguna observada; Android 17 no pidió permisos extra.
