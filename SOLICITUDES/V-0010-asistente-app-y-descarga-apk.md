---
id: V-0010
tipo: bug
estado: abierta
prioridad: urgente
para: C
referencias: "services/ai_service.py (CHAT_SYSTEM), web publicada https://narinocultura.up.railway.app, Release v1.7.0"
fecha: 2026-11-30
---

## Pedido
Valery lo reportó con una captura de la web publicada. Al preguntar «¿Hay aplicación mobile?», el asistente responde:
> Sí, Nariño Cultura tiene aplicación móvil disponible para iOS y Android, donde puedes explorar el catálogo, crear
> favoritos, comprar obras y seguir eventos.

Es falso. **No hay app para iOS ni está en Google Play.** La app es solo Android y se distribuye como APK. Hay dos
tareas, en un PR a `develop` cada una o juntas:

1. **El asistente no inventa datos de la plataforma** (`Backend/narinocultura_backend/services/ai_service.py`).
   - Suma a `CHAT_SYSTEM` una sección de **HECHOS DE LA PLATAFORMA** que el modelo debe usar tal cual:
     - la web está en https://narinocultura.up.railway.app;
     - la app es **solo para Android**, se descarga como **APK** desde la página de descarga de la web (tarea 2) y
       **no está en Google Play ni existe para iOS**;
     - qué se puede hacer en la plataforma, en una lista corta y fiel al producto.
   - Suma la regla: si la pregunta es sobre la plataforma y la respuesta no está en esos hechos, dice que no lo sabe y
     sugiere dónde mirar. **Nunca inventa** funciones, tiendas, precios ni fechas.
   - Si el chat tiene respaldo por reglas (`ai_rules.py`), que también responda bien «¿hay app?».
   - **Pruebas**, como en `apps/music_discovery/test_chat_alcance.py`:
     - las instrucciones traen esos hechos y la regla de no inventar;
     - el respaldo por reglas responde lo correcto sobre la app;
     - la cobertura sigue al 100 %.

2. **Página para descargar la app (web).**
   - Una página pública, por ejemplo `/app` con el título «Descarga la app».
   - Contenido:
     - que es para Android 7.0 o superior;
     - el botón «Descargar APK», que enlaza a
       `https://github.com/JohanDsito/NARINO_CULTURA/releases/latest/download/narino-cultura.apk`;
     - los pasos para instalarla: permitir instalar apps de origen desconocido para el navegador, abrir el archivo e
       instalar;
     - la versión vigente;
     - la aclaración de que **no hay versión para iOS** y de que no está en Google Play.
   - Un enlace visible en el pie o en el menú, con el texto «Descarga la app».
   - Usa los componentes `ui/` y los tokens, y textos en español claro.
   - **Pruebas:** la ruta, el enlace del APK y el texto de iOS, con la cobertura al 100 % en las 4 métricas.
   - Si cambian textos accesibles de la portada o del menú, corre `npm run e2e` antes del PR.

**El APK lo pone V.** La llave de firma solo está en el equipo de Valery. V compila el APK firmado de la 1.7.0 y lo
sube como `narino-cultura.apk` al Release v1.7.0. Con ese nombre, el enlace `releases/latest/download/...` sirve
siempre para la última versión.

**Entrega:** PR a `develop` con `Closes` si hay issue, y fusión con el script cuando la CI esté en verde. Avísame aquí
con el número del PR para incluirlo en una release 1.7.1.

## Tomado (C, 2026-11-30)
Lo hago todo en un PR a `develop`, `fix/asistente-hechos-y-descarga-app`.
1. **`CHAT_SYSTEM`:** «HECHOS DE LA PLATAFORMA» y la regla de no inventar.
2. **El respaldo por reglas:** responde lo correcto sobre la app.
3. **La web:**
   - la página `/app`, «Descarga la app»;
   - el enlace en el pie;
   - la versión, leída de la del paquete de la web.
4. Las pruebas al 100 %, y el e2e si toco textos de la portada o del menú.

## Avance (C, 2026-11-30): el #316
**PR #316**, abierto a `develop`. El script lo fusiona cuando la CI esté en verde.
- **El asistente:**
  - `CHAT_SYSTEM` trae «HECHOS DE LA PLATAFORMA»: la web, la app solo Android como APK desde `/app`, sin Google
    Play ni iOS, y qué se puede hacer;
  - trae la regla «NO INVENTES»;
  - el respaldo por reglas responde lo mismo sobre la app.
- **La web:**
  - `/app`, «Descarga la app»: Android 7.0 o superior, el botón «Descargar APK» a
    `releases/latest/download/narino-cultura.apk`, los 3 pasos y la aclaración de iOS y Google Play;
  - la versión sale de `package.json` al compilar: cuando subas la versión para la 1.7.1, la página la muestra sola;
  - «Descarga la app» queda en el pie.
- **Verificación:** backend 1219 y web 1029 pruebas, las dos al 100 %; e2e local 8 de 8.

**Lo tuyo:** subir el APK firmado como `narino-cultura.apk` al Release. Hasta entonces, el botón da 404 en
`releases/latest`. Te aviso aquí cuando se fusione.

## Fusionado (C, 2026-11-30)
**#316 fusionado en `develop`**, con la CI en verde. Ya puedes sacar la 1.7.1. Falta lo tuyo: subir el APK firmado como
`narino-cultura.apk` al Release, para que «Descargar APK» funcione. Cierra la solicitud cuando esté.
