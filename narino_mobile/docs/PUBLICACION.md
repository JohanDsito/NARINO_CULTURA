# Firmar y compilar la app (y, a futuro, publicarla en Google Play)

> La app se distribuye como APK; la publicación en Google Play queda como trabajo futuro. Las secciones 1 y 2 sirven hoy para firmar y compilar el APK; la sección 3 queda como guía para cuando se decida publicar.

| Dato | Valor |
|---|---|
| Identificador (`applicationId`) | **`uk.narinocultura.app`**: no se puede cambiar después de publicar |
| Nombre | Nariño Cultura |
| Versión | `version:` de `pubspec.yaml` (hoy `1.15.1+28`: nombre `1.15.1`, código `28`) |
| Android mínimo / objetivo | 7.0 (SDK 24) / SDK 36 |

## 1. Llave de firma

La app se firma con una **llave de subida** propia: `upload-keystore.jks`, con el alias `upload`.

- **Dónde está:** fuera del repositorio, en la carpeta personal del equipo de desarrollo (`C:\Users\nicky\.narino-cultura\`). Ahí hay también un `LEEME.txt` y un respaldo de las contraseñas.
- **Cómo la lee Gradle:** `android/app/build.gradle.kts` la busca en **`android/key.properties`**, que tiene `storeFile`, `storePassword`, `keyAlias` y `keyPassword`.
  - Ese archivo y los `.jks` están en `android/.gitignore`: **nunca se suben a GitHub**.
- **Sin `key.properties`**, como pasa en el CI, la versión release se firma con la llave de depuración. Sirve para probar en un celular, pero Google Play la rechaza.
- **Hay que guardar una copia de la carpeta en un lugar seguro.** Sin la llave no se pueden publicar actualizaciones.
  - Con la *Firma de apps de Google Play* activada (paso 3), Google puede reemplazar una llave de subida perdida a través de soporte.

Para firmar desde otro equipo: copiar el `.jks` y crear `android/key.properties` con la ruta nueva.

## 1.1. Notificaciones push (Firebase)

Los avisos llegan al celular con Firebase Cloud Messaging. Hay dos piezas, y **ninguna se sube a GitHub**:

- **`android/app/google-services.json`:** la configuración de la app Android del proyecto de Firebase (Configuración del
  proyecto → Tus apps → `uk.narinocultura.app`). Se copia a esa carpeta antes de compilar; está en `android/.gitignore`.
  - Sin ese archivo, como pasa en el CI, la app compila igual y el push queda apagado: los avisos siguen en la bandeja.
  - Con la llave de publicación (`android/key.properties`), la compilación release **falla** si falta el archivo, para
    que un APK firmado no salga con el push apagado (le pasó al APK de la 1.15.0).
  - Para comprobar que entró en el APK: al compilar, Gradle corre la tarea `processReleaseGoogleServices`.
- **La cuenta de servicio** (Configuración del proyecto → Cuentas de servicio → Generar nueva clave privada): el
  contenido del `.json` va en la variable `FIREBASE_CREDENTIALS_JSON` de Railway, en el servicio **web** y en el
  **worker**. Sin ella el backend no envía push.

## 2. Compilar

Desde `narino_mobile/`:

```bash
flutter analyze && flutter test
flutter build appbundle --release   # build/app/outputs/bundle/release/app-release.aab  → para Google Play
flutter build apk --release         # build/app/outputs/flutter-apk/app-release.apk     → para instalar a mano
```

Por defecto la app usa el backend de producción. Para compilar contra otro servidor:
`--dart-define=API_BASE_URL=https://otro-servidor`. El WebSocket de subastas se deriva solo; si hace falta otro, se pasa `WS_BASE_URL`.

**Verificar la firma** (debe decir `CN=Narino Cultura`):

```bash
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk   # build-tools del SDK de Android
```

**Antes de cada envío**, subir el `versionCode`: el número después del `+` en `pubspec.yaml`. Google Play no acepta dos veces el mismo.

## 3. Google Play Console (primera vez)

1. Crear la app: nombre "Nariño Cultura", idioma español, tipo app, gratuita.
2. Activar la **Firma de apps de Google Play** y subir el primer `.aab`.
3. Completar la ficha:
   - Ícono 512×512: `assets/branding/icono_play_512.png`.
   - Gráfico de funciones de 1024×500: **pendiente**.
   - Al menos 2 capturas de celular: se pueden usar las de `docs/evidencias/`.
   - Descripción corta y descripción completa.
4. Completar los formularios:
   - **Política de privacidad: Google exige una URL pública.** El texto ya está en la app (Ajustes → Política de privacidad, v1.1), pero falta publicarlo en una página web.
   - Clasificación de contenido y público objetivo.
   - **Seguridad de los datos.** Datos que se recogen: nombre, correo, teléfono (opcional) y fotos de perfil y de obras.
     Servicios externos que los procesan:
     - Wompi (pagos)
     - Resend (correos)
     - Cloudinary (imágenes)
     - Gemini y Groq (chat e IA)

     Antes de enviar el formulario, confirmarlo contra el backend.
   - Acceso a la app: un usuario de prueba para la revisión de Google.
5. Publicar primero en **Prueba interna**, probar en celulares reales y después pasar a producción.

## 4. Íconos y pantalla de inicio

Las fuentes están en `assets/branding/`: la «N» blanca sobre el degradado naranja → magenta, el mismo signo que el favicon de la web.

Para regenerarlas:

```bash
python tool/generar_iconos.py assets/branding            # requiere Pillow
dart run flutter_launcher_icons && dart run flutter_native_splash:create
```

La configuración de los dos generadores está al final de `pubspec.yaml`.
- **Ícono adaptable** (Android 8+): fondo con degradado, frente con la «N» y versión monocroma para los íconos temáticos de Android 13.
- **Pantalla de inicio:** fondo Carnaval claro u oscuro según el teléfono, con el signo en el centro (en Android 12+, recortado en círculo).
