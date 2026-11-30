# Backend de Nariño Cultura

API REST en **Django 5 + Django REST Framework**, con WebSockets (Django Channels y Daphne), tareas en segundo plano
(Celery y Celery Beat) y Redis. Es el único backend de la web (`Front/Narino_Front`) y de la app (`narino_mobile`).

## Requisitos

- **Python 3.12**, la versión de la CI.
- **PostgreSQL 16** en producción y en las pruebas e2e. En desarrollo es opcional: sin las variables `DB_*` se usa
  SQLite.
- **Redis**, opcional en desarrollo. Sin `REDIS_URL`, el caché, los WebSockets y Celery funcionan en memoria, y las
  tareas se ejecutan en el mismo proceso.

## Instalación

Desde `Backend/`:

```bash
python3.12 -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements-dev.txt
cp .env.example .env               # y completa los valores
```

**No subas el `.env` a git.** `.env.example` explica cada variable. En desarrollo basta con `SECRET_KEY`. Lo demás
es opcional:
- base de datos: `DB_*`;
- Redis: `REDIS_URL`;
- pagos: `WOMPI_*`, con las llaves de **pruebas**;
- correo: `RESEND_*` o `EMAIL_*`;
- archivos: `CLOUDINARY_*`;
- inteligencia artificial: `GEMINI_API_KEY` y `GROQ_API_KEY`. Sin ellas, la IA responde con reglas.

## Correr en desarrollo

`manage.py` usa por defecto la configuración de **producción**. En desarrollo hay que indicarla:

```bash
cd narinocultura_backend
export DJANGO_SETTINGS_MODULE=config.settings.development
python manage.py migrate
python manage.py seed_music_genres           # catálogo de géneros musicales
python manage.py create_admin                # administrador inicial, con ADMIN_EMAIL y ADMIN_PASSWORD
python manage.py seed_demo --confirmar       # opcional: usuarios @demo.test y datos de ejemplo
daphne -b 127.0.0.1 -p 8000 config.asgi:application   # HTTP y WebSockets
```

**Celery**, en otra terminal, solo si hay Redis:

```bash
celery -A config.celery worker --beat --loglevel=info
```

La documentación de la API (OpenAPI) queda en `/api/schema/`, y Swagger UI en `/api/docs/`.

## Pruebas

Son los mismos comandos que la CI. Se corren desde `narinocultura_backend` con `DJANGO_SETTINGS_MODULE=config.settings.test` y
`SECRET_KEY=ci-only-clave-de-pruebas-no-usar-en-produccion`:

```bash
ruff check --config ../pyproject.toml .
python manage.py makemigrations --check --dry-run
python -m coverage run --rcfile=../pyproject.toml --source=. manage.py test apps
python -m coverage report --rcfile=../pyproject.toml --fail-under=95
python -m coverage json --rcfile=../pyproject.toml && python ../scripts/coverage_criticos.py
```

- **Sin `--config` ni `--rcfile` las cifras salen mal:** ruff da falsos errores y la cobertura cambia.
- **Qué exige la CI:**
  - al menos 95 % de cobertura total;
  - al menos 90 % en cada grupo crítico (`scripts/coverage_criticos.py`): pagos, subastas, eventos, usuarios, tienda e
    IA.
- **Hoy:** la suite está al 100 %.

## Despliegue en Railway

El despliegue sale de la rama `main`. El `Procfile` define dos procesos:

- **`web`:**
  1. `migrate`;
  2. `collectstatic`;
  3. `seed_music_genres`;
  4. `create_admin`;
  5. **Daphne**, que atiende HTTP y WebSockets en `$PORT`.
- **`worker`:**
  1. `scripts/esperar_migraciones.sh`, que espera a que `web` termine las migraciones (no las ejecuta);
  2. **Celery** con Beat incluido (`celery -A config.celery worker --beat`).

El `Dockerfile` reproduce el arranque de `web`.

**Variables en producción:**
- **Sin estas, `config/settings/production.py` se niega a arrancar:**
  - `SECRET_KEY`, que no puede ser el valor por defecto;
  - `ALLOWED_HOSTS`;
  - `WOMPI_EVENTS_SECRET`.
- **`NUM_PROXIES`:** cuántos proxies hay delante de Daphne. En Railway es `1`, el valor por defecto. Con él, los
  límites de intentos usan la IP real.
- **Servicios:** `DB_*` (PostgreSQL), `REDIS_URL`, `CORS_ALLOWED_ORIGINS`, `CSRF_TRUSTED_ORIGINS`,
  `FRONTEND_BASE_URL`, `API_BASE_URL`, y las de correo, Cloudinary, Wompi e IA de `.env.example`.

## Celery Beat

El worker trae Beat incluido. Las tareas periódicas están en `CELERY_BEAT_SCHEDULE` (`config/settings/base.py`):

| Tarea | Frecuencia |
|---|---|
| Cerrar las subastas vencidas | Cada 60 s |
| Cancelar las órdenes de subasta sin pagar (`AUCTION_PAYMENT_HOURS`, 48 h por defecto) | Cada 15 min |
| Liberar las obras de las compras directas sin pagar (`DIRECT_ORDER_PAYMENT_HOURS`, 2 h por defecto) | Cada 5 min |
| Recordar los eventos a sus inscritos (`EVENT_REMINDER_HOURS`, 24 h antes por defecto) | Cada 15 min |
| Recordar al artista que mantenga su perfil al día (RF40), tras `PROFILE_REMINDER_DAYS` sin actividad (30 por defecto) | Cada día, a las 10:00 |
| Limpiar los refresh tokens vencidos | Cada día, a las 4:00 |
| Borrar los datos que cumplieron su plazo de retención | Cada día, a las 3:30 |

Las tareas diarias tienen hora fija, no "cada 24 h". Beat guarda su calendario en un archivo que se pierde en cada
despliegue, y con despliegues diarios una tarea "cada 24 h" nunca llegaría a correr. Solo puede haber **un** Beat:
para tener varios workers, Beat debe ir en un proceso aparte.

## Licencia

Apache 2.0. Ver [`LICENSE`](../LICENSE).
