# Despliegue de la web en Cloudflare Pages

La web (`Front/Narino_Front`, React + Vite) es un sitio estático: se compila a `dist/` y Cloudflare Pages lo sirve.
El backend sigue en Railway (ver el [README](../README.md#despliegue)). Esta guía solo cubre la web y lo que hay que
cambiar en Railway para que el backend acepte el nuevo origen.

## 1. Build en Cloudflare Pages

| Ajuste | Valor |
|---|---|
| Repositorio / rama de producción | el del proyecto, rama `main` |
| Directorio raíz (*Root directory*) | `Front/Narino_Front` |
| Comando de build | `npm ci && npm run build` (`npm run build` ejecuta `tsc -b && vite build`) |
| Directorio de salida | `dist` |
| Versión de Node | `22`, la que usa el CI (`.github/workflows`). Se fija con el archivo `Front/Narino_Front/.nvmrc` (Pages también acepta `.node-version` o la variable `NODE_VERSION`; **no** lee el campo `engines` de `package.json`) |

Variables de entorno de la web (se leen al compilar, no en tiempo de ejecución; si cambian hay que volver a desplegar):

| Variable | Para qué | Valor |
|---|---|---|
| `VITE_API_BASE_URL` | URL del backend | Opcional: si falta se usa `https://narinocultura-production.up.railway.app` (`src/config/api-default.ts`). Ponla solo si la API cambia de dirección; sin barra final ni `/api/v1` |
| `VITE_WS_URL`, `VITE_WOMPI_PUBLIC_KEY`, `VITE_GOOGLE_MAPS_API_KEY` | Opcionales (ver `src/vite-env.d.ts`) | Solo si se usan |

## 2. Rutas de la SPA (`/privacidad`, `/events/5`, recargar…)

No hace falta un archivo `_redirects`. Según la documentación de Cloudflare Pages (*Serving Pages*), si no hay un archivo estático
ni un `404.html` para la ruta pedida, Pages devuelve el `index.html` raíz con código 200 y el router de React resuelve la ruta
en el navegador. Así `https://<dominio>/privacidad` funciona abierta directo, al recargar y sin sesión.

Condición importante: **no debe existir un `404.html` en la raíz de `dist/`** (un `404.html` en la raíz desactiva ese
comportamiento). Hoy `Front/Narino_Front/public/` no lo tiene; si algún día se agrega una página 404 estática, hay que ponerla en un
subdirectorio de los assets o añadir reglas `_redirects` explícitas. (Un `/* /index.html 200` en `_redirects` no es necesario y Pages
lo marca como bucle.)

## 3. Dominio propio

1. En Cloudflare Pages del proyecto: **Custom domains → Set up a custom domain** y agrega `narinocultura.uk` (apex) y, si se usa,
   `www.narinocultura.uk`. Como el DNS ya está en Cloudflare, Pages crea los registros `CNAME` y el certificado.
2. Elige cuál es el dominio principal y redirige el otro hacia él (regla de redirección de Cloudflare o *Bulk Redirects*), para que
   la política de privacidad tenga una sola URL pública estable: `https://narinocultura.uk/privacidad`.
3. Los registros de correo (Resend, `noreply@narinocultura.uk`) viven en el mismo DNS: no se tocan.

## 4. Backend (Railway): variables que hay que revisar

El navegador llamará a la API desde el origen nuevo (`https://narinocultura.uk`, y `https://www.narinocultura.uk` si se usa), así que
en el servicio **web** de Railway (y en el **worker**, que comparte configuración) revisa:

| Variable | Dónde se lee | Qué poner |
|---|---|---|
| `CORS_ALLOWED_ORIGINS` | `config/settings/base.py` (django-cors-headers). En producción CORS nunca queda abierto: sin el origen, el navegador bloquea las llamadas | Lista separada por comas con **cada** origen de la web, con esquema y sin barra final: `https://narinocultura.uk,https://www.narinocultura.uk`. Si se usan despliegues de vista previa, agrega también su `https://<proyecto>.pages.dev` |
| `CSRF_TRUSTED_ORIGINS` | `config/settings/base.py` | Los mismos orígenes (hoy solo importa para el panel `/admin/`, la web usa JWT) |
| `FRONTEND_URL` (o `FRONTEND_BASE_URL`; si están las dos gana `FRONTEND_URL`) | `settings.FRONTEND_URL`: enlaces de los correos (verificar correo, restablecer contraseña, inicio de sesión, órdenes, eventos, ventas) en `services/email_service.py` y `services/notification_emails.py` | `https://narinocultura.uk` (el dominio principal). Es lo que hace que los enlaces de los correos apunten a la web nueva |
| `APK_DOWNLOAD_URL` | `settings.APK_DOWNLOAD_URL`: botón "Descargar la app" de la página pública `/compartir/obras/<id>/` (solo acepta `http(s)://`) | URL de descarga del APK. Vacía: el botón no aparece. El botón "Ver en la web" de esa página sale solo si `FRONTEND_URL` es `https://` y no es localhost |
| `ALLOWED_HOSTS` | `config/settings/base.py` | **No cambia**: son los nombres del backend (`narinocultura-production.up.railway.app`), no los de la web |
| `API_BASE_URL` | `config/settings/base.py` (URLs absolutas de archivos locales) | **No cambia** (es la URL del backend) |

Otros puntos:

- **Wompi:** la web arma la URL de retorno con `window.location.origin` (`src/hooks/useStartPayment.ts`), así que el retorno
  tras pagar sigue el dominio desde el que se paga sin tocar nada. El webhook de eventos de Wompi apunta al backend
  (`/api/v1/payments/wompi-webhook/`) y no cambia.
- **WebSockets (subastas):** el backend no valida el origen de la conexión; si la web usa `VITE_WS_URL`, debe seguir apuntando al backend.
- Después de cambiar variables en Railway, redespliega `web` y `worker`.

## 5. Verificación

1. `curl -I https://narinocultura.uk/privacidad` debe responder `HTTP/2 200` (sin sesión, sin cookies) y `content-type: text/html`.
2. Abre `https://narinocultura.uk/privacidad#eliminar-cuenta` en una ventana privada: carga la política y baja a la sección 10.
3. Recarga una ruta interna (`/events`, `/artworks`): no debe dar 404.
4. Inicia sesión y revisa en la consola del navegador que no haya errores de CORS contra la API.
5. Registra una cuenta de prueba y comprueba que el correo de verificación enlaza al dominio nuevo.
6. Esa misma URL pública (`https://narinocultura.uk/privacidad`) es la que irá en Play Console como política de privacidad si la app se publica
   (la app se distribuye como APK; la publicación en Google Play queda como trabajo futuro), y con
   `#eliminar-cuenta` como enlace de eliminación de cuenta.
