# Evidencias v11: el código de la versión 1.7.0

Sacadas por V el 2026-11-30 sobre `develop` en el commit `40cc2f0ca3ecfeedac1eb3187d6c14abe226d1ad`, la fusión del #314.
Ese commit trae RF40 a RF44 en el backend, la web y la app (#314), y la licencia y el README del backend (#313). La
release 1.7.0 (PR #315) solo cambia el número de versión y el CHANGELOG sobre ese código.

Las rutas locales de las salidas se acortaron a `<repo>`, `<venv>` y `<python>`. No se cambió nada más.

## Cifras

| Suite | Pruebas | Cobertura | Archivo |
|---|---|---|---|
| Backend (Django + DRF) | 1215, todas OK | **100 %**: 5136 sentencias y 1503 ramas. Los 6 grupos críticos al 100 % | `01_backend.txt` |
| Web (React + Vitest) | 1026 de 1026, en 123 archivos | **100 % en las 4 métricas**: 3047 sentencias, 2488 ramas, 1254 funciones y 2747 líneas | `02_web.txt` |
| App (Flutter) | 2282 de 2282 | **100 %**: 12 713/12 713 líneas (DA) y 3941/3941 ramas (BRDA) | `03_app.txt` |

Además:
- **Backend:** `ruff` sin errores y `makemigrations --check` sin migraciones pendientes. Python 3.12.
- **Web:** `tsc -b`, `eslint` y `vite build` sin errores. Con `TZ=UTC`, como la CI, y Node 24.18 (la CI usa Node 22).
- **App:** `flutter analyze` sin avisos, con Flutter 3.44.4 y `TZ=UTC`.

**Pruebas por aplicación del backend** (`def test_` en 85 archivos):

| Aplicación | Pruebas | Archivos |
|---|---|---|
| administration | 56 | 4 |
| artists | 107 | 9 |
| artworks | 100 | 7 |
| auctions | 113 | 10 |
| events | 152 | 10 |
| marketplace | 133 | 10 |
| music_discovery | 78 | 6 |
| musicians | 75 | 5 |
| notifications | 123 | 6 |
| payments | 43 | 4 |
| system | 60 | 6 |
| users | 175 | 8 |
| **Total** | **1215** | **85** |

**API:** `manage.py spectacular` da **80 rutas** bajo `/api/v1/` y **123 operaciones**. La ruta nueva es
`admin/artists/{slug}/endorsement/` (PUT), del respaldo de Corpocarnaval (RF43).

**Pruebas de extremo a extremo:**
- los 3 navegadores siguen siendo los de `evidencias-v9` (24 de 24);
- la CI las repitió en Chromium sobre el #314 y sobre la release.

## Cómo se reproduce

```
git checkout 40cc2f0c
```

Después se corren los comandos de CLAUDE.md §5 en los tres proyectos: la web y la app con `TZ=UTC`.
