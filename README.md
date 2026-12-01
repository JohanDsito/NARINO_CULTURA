# Nariño Cultura

**Plataforma digital para la gestión, difusión y comercialización del ecosistema artístico de Nariño, Colombia.**

Proyecto de grado de Ingeniería de Software · Universidad Cooperativa de Colombia, campus Pasto · en colaboración con Corpocarnaval.

![Backend CI](https://github.com/JohanDsito/NARINO_CULTURA/actions/workflows/backend-ci.yml/badge.svg)
![Frontend CI](https://github.com/JohanDsito/NARINO_CULTURA/actions/workflows/frontend-ci.yml/badge.svg)
![Mobile CI](https://github.com/JohanDsito/NARINO_CULTURA/actions/workflows/mobile-ci.yml/badge.svg)
![E2E](https://github.com/JohanDsito/NARINO_CULTURA/actions/workflows/e2e.yml/badge.svg)
![Django](https://img.shields.io/badge/Django-5.1-0C4B33)
![React](https://img.shields.io/badge/React-19-61DAFB)
![Flutter](https://img.shields.io/badge/Flutter-Android-02569B)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-Railway-336791)

---

## En producción

| | |
|---|---|
| Web | <https://narinocultura.up.railway.app> |
| API (documentación interactiva) | <https://narinocultura-production.up.railway.app/api/docs/> |
| App Android (APK de la última versión) | <https://github.com/JohanDsito/NARINO_CULTURA/releases/latest/download/narino-cultura.apk> |
| Versiones y cambios | [Releases](https://github.com/JohanDsito/NARINO_CULTURA/releases) · [CHANGELOG](CHANGELOG.md) |

## Qué hace

Reúne en un solo lugar a artistas, artesanos, músicos y gestores culturales con el público:

- **Perfiles** de artistas y músicos, con seguidores y reseñas.
- **Catálogo y venta directa** de obras, con pago en línea por **Wompi**.
- **Subastas en tiempo real** (WebSocket), con cierre automático y orden de pago para el ganador.
- **Agenda cultural**: eventos con moderación, inscripción y extracción de datos desde flyers con IA.
- **Descubrimiento musical** en lenguaje natural y un asistente conversacional.
- **Notificaciones** por correo y dentro de la plataforma.
- **Panel de administración**: moderación, usuarios, transacciones y métricas.
- **Portafolio multimedia** y talleres con colaboradores, oficios y contacto para cada artista.
- **Web y app con el mismo contrato**: los mismos textos, estados y colores (`docs/GLOSARIO.md` y `docs/TOKENS_VISUALES.md`).

## Arquitectura

```
                 ┌──────────────┐   ┌──────────────────┐
                 │ Web (React)  │   │ App (Flutter)    │
                 └──────┬───────┘   └────────┬─────────┘
                        │  HTTPS (REST + JWT) · WebSocket
                        ▼
┌───────────────────────────────────────────────────────────┐
│ Backend · Django REST Framework + Channels (Daphne)       │
│   api/v1/…   ws/auctions/{id}/                            │
└──────┬───────────────┬──────────────┬─────────────────────┘
       │               │              │
  PostgreSQL         Redis      Worker Celery + Beat ──► Resend (correos)
                 (caché, colas,   (cierre de subastas,
                  canales WS)      vencimiento de órdenes,
                                   envío de notificaciones)

Servicios externos: Wompi (pagos) · Cloudinary (archivos) · Resend (correo) · Google Gemini y Groq (IA)
```

| Capa | Tecnología |
|---|---|
| Backend | Django 5.1, Django REST Framework 3.15, SimpleJWT, Channels 4.1 / Daphne, drf-spectacular (OpenAPI) |
| Tareas asíncronas | Celery 5.4 + Beat sobre Redis |
| Base de datos | PostgreSQL (producción) · SQLite en memoria (pruebas) |
| Web | React 19, TypeScript, Vite, Tailwind CSS, TanStack Query, Zustand |
| Móvil | Flutter (Android), Riverpod, go_router, Dio, en `narino_mobile/` |
| IA | Google Gemini (principal) y Groq (respaldo) por API REST desde Django, con reglas locales si no responden |
| Integraciones | Wompi (pagos), Resend (correo), Cloudinary (multimedia) |
| Despliegue | Railway: servicios `web`, `worker`, PostgreSQL y Redis |

## Estructura del repositorio

```
NARINO_CULTURA/
├── Backend/
│   ├── narinocultura_backend/   # Proyecto Django
│   │   ├── apps/                # users, artists, artworks, marketplace, auctions,
│   │   │                        # payments, events, musicians, music_discovery,
│   │   │                        # notifications, administration, system
│   │   ├── services/            # Lógica de negocio (subastas, pagos, notificaciones…)
│   │   ├── config/              # settings/{base,production,development,test}.py, celery, asgi
│   │   ├── templates/emails/    # Plantillas de correo
│   │   └── tests/               # Factories y utilidades de prueba
│   ├── Dockerfile · Procfile    # Despliegue en Railway
│   ├── requirements.txt         # Dependencias de producción
│   └── requirements-dev.txt     # Producción + herramientas de prueba (CI y local)
├── Front/Narino_Front/          # Aplicación web (React + Vite), con pruebas e2e en e2e/
├── narino_mobile/               # Aplicación móvil (Flutter), con integration_test/ para dispositivo
├── docs/                        # Documentación (ver docs/README.md)
├── tools/                       # Medición de disponibilidad y de rendimiento
└── .github/workflows/           # CI del backend, la web, la app, e2e y el monitor de disponibilidad
```

## Ejecutar el backend en local

Requisitos: Python 3.12. PostgreSQL y Redis son opcionales en desarrollo.

```bash
cd Backend/narinocultura_backend
python -m venv venv
venv\Scripts\activate          # Windows  (Linux/macOS: source venv/bin/activate)
pip install -r ../requirements-dev.txt
cp ../.env.example ../.env     # y completa las variables
python manage.py migrate
python manage.py runserver
```

- API: `http://localhost:8000/api/v1/`
- Documentación interactiva (Swagger): `http://localhost:8000/api/docs/`
- Sin `REDIS_URL`, las tareas de Celery se ejecutan en el mismo proceso.

### Pruebas

```bash
cd Backend/narinocultura_backend
DJANGO_SETTINGS_MODULE=config.settings.test python manage.py test apps
```

Las pruebas usan SQLite en memoria y no llaman a servicios externos. Para revisar el lint en local:

```bash
ruff check --config ../pyproject.toml .
```

### Calidad en los tres proyectos

Cada pull request pasa por la CI de su parte. Los tres proyectos mantienen el **100 % de cobertura de líneas y ramas**:

| Parte | Workflow | Qué comprueba |
|---|---|---|
| Backend | `backend-ci.yml` | `ruff`, migraciones al día y pruebas con cobertura: mínimo 95 % global y 90 % en cada grupo crítico (pagos, subastas, eventos, usuarios y tienda) |
| Web | `frontend-ci.yml` · `e2e.yml` | `tsc`, ESLint, Vitest con cobertura, build, y Playwright de punta a punta con Lighthouse |
| App | `mobile-ci.yml` | `flutter analyze`, pruebas con cobertura y el APK de prueba |

Las pruebas de integración y de rendimiento de la app (MO-IN y MO-PE) corren en un teléfono contra un backend
local: ver [`narino_mobile/integration_test/README.md`](narino_mobile/integration_test/README.md).

## Variables de entorno principales

| Grupo | Variables |
|---|---|
| Django | `SECRET_KEY`, `DEBUG`, `ALLOWED_HOSTS`, `CORS_ALLOWED_ORIGINS`, `CSRF_TRUSTED_ORIGINS`, `FRONTEND_BASE_URL`, `API_BASE_URL` |
| Datos | `DB_ENGINE`, `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `REDIS_URL` |
| Pagos (Wompi) | `WOMPI_BASE_URL`, `WOMPI_PUBLIC_KEY`, `WOMPI_PRIVATE_KEY`, `WOMPI_INTEGRITY_KEY`, `WOMPI_EVENTS_SECRET` |
| Correo | `RESEND_API_KEY`, `RESEND_FROM_EMAIL`, `EMAIL_FROM_NAME` |
| Archivos | `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET` |
| IA | `GEMINI_API_KEY`, `GROQ_API_KEY` (opcionales; sin ellas la IA responde con reglas) |
| Subastas | `AUCTION_PAYMENT_HOURS` (plazo de pago del ganador, 48 h por defecto) |
| Compras | `DIRECT_ORDER_PAYMENT_HOURS` (cuánto reserva una compra directa sus obras mientras se paga, 2 h por defecto) |
| Eventos | `EVENT_REMINDER_HOURS` (anticipación del recordatorio a los inscritos, 24 h por defecto) |
| Administrador inicial | `ADMIN_EMAIL`, `ADMIN_PASSWORD` (solo si el administrador no existe) |

En producción el servidor no arranca sin `SECRET_KEY`, `ALLOWED_HOSTS` y `WOMPI_EVENTS_SECRET`.

## Despliegue

El backend y la web se despliegan en **Railway** desde la rama `main`. La web se describe en
[`docs/DESPLIEGUE_WEB.md`](docs/DESPLIEGUE_WEB.md); el backend usa el directorio raíz `/Backend`:

| Servicio | Proceso |
|---|---|
| `web` | `migrate` → `create_admin` → Daphne (HTTP + WebSocket) |
| `worker` | espera a que `web` termine `migrate` (`scripts/esperar_migraciones.sh`) → `celery -A config.celery worker --beat` |
| PostgreSQL · Redis | Servicios administrados de Railway |

Cada fusión a `main` despliega automáticamente. Los webhooks de Wompi llegan a `/api/v1/payments/wompi-webhook/`.
Cada versión es una etiqueta `vX.Y.Z` con su Release y el APK firmado; el flujo de ramas está en
[`docs/FLUJO_GIT.md`](docs/FLUJO_GIT.md).

## Cómo se organiza el trabajo

- **Issues con plantilla:** historia de usuario, tarea, caso de prueba o error, en [`.github/ISSUE_TEMPLATE/`](.github/ISSUE_TEMPLATE/). Cada issue tiene su código en el título, su tipo y su área en las etiquetas, y su **definición de terminado**.

  | Tipo | Título | Ejemplo |
  |---|---|---|
  | Historia de usuario | `HU-NN — …` | `HU-15 — Publicar una obra artística` |
  | Tarea de una historia en una plataforma | `HU-NN · Web/App/Backend — …` | `HU-15 · App — Publicar una obra artística` |
  | Caso de prueba | `CP-…` (web y backend) o `MO-…` (app) | `MO-ACC-02 — Navegación con TalkBack activado` |
  | Requisito no funcional | `RNFNN — …` | `RNF07 — Medición reproducible de escrituras` |
- **Sprints:** cada issue pertenece a un hito (Sprint 1 a 7, Pruebas o Backlog). El tablero del proyecto en GitHub muestra su estado.
- **Pull requests:** salen de `develop` según [`docs/FLUJO_GIT.md`](docs/FLUJO_GIT.md), con la lista de revisión de [`.github/pull_request_template.md`](.github/pull_request_template.md), y se fusionan con la CI en verde.

## Documentación

Toda la documentación está en [`docs/`](docs/README.md): el documento técnico del proyecto, la colección de Postman para la prueba de punta a punta y el material histórico.

## Equipo

| Integrante | Rol |
|---|---|
| Johan David Delgado Delgado | Product Owner · Backend, pagos, IA, despliegue |
| Valery Nickol Rosero Molina | Scrum Master · Aplicación móvil (Flutter) |
| Juan Manuel Matabanchoy Cabrera | Desarrollador · Aplicación web (React) |

Universidad Cooperativa de Colombia · Facultad de Ingeniería · San Juan de Pasto, 2026.
