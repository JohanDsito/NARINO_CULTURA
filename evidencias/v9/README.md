# Evidencias v9

Sacadas por C el 2026-11-30 de un solo commit etiquetado:

- **Etiqueta:** `evidencias-v9`
- **Commit:** `98728083799a79ff3157d825d94c08e74da59f8b`, el `develop` con el backlog final (V-0007). Sobre v8 suma:
  - RF31, las recomendaciones (#297 y #300);
  - RF34, crear cuentas desde el panel (#302);
  - RF25, la prueba del marcador del mapa (#301);
  - «Fotos y videos», el portafolio multimedia del #70 (#298);
  - el rendimiento del #152 (#299 y #303);
  - el documento técnico (#292).
- **Entorno:** Python 3.12.16, Node 24.21.0 y Flutter 3.44.4, las mismas versiones que la CI. La web se instaló con
  `npm ci` sobre su `package-lock.json`. La web y la app se corrieron con `TZ=UTC`, como en la CI.

Todas las cifras salen de las salidas completas de esta carpeta. No hay cifras escritas a mano.

## Cifras

| Suite | Pruebas | Cobertura | Archivo |
|---|---|---|---|
| Backend (Django + DRF) | 1177, todas OK | **100 %**: 4978 sentencias y 1455 ramas. Los 6 grupos críticos (pagos, subastas, eventos, usuarios, tienda e IA) al 100 % | `01_backend.txt` |
| Web (React + Vitest) | 997 de 997 | **100 % en las 4 métricas**: 2936/2936 sentencias, 2388/2388 ramas, 1202/1202 funciones y 2660/2660 líneas | `02_web.txt` |
| App (Flutter) | 2261 de 2261 | **100 %**: 12 481/12 481 líneas (DA) y 3875/3875 ramas (BRDA) | `03_app.txt` |
| e2e (Playwright, Chromium, como la CI) | 8 de 8 | — | `04_e2e_chromium.txt` |
| e2e en los 3 navegadores (Chromium, Firefox y WebKit) | 24 de 24 (8 × 3), 0 fallos | — | `05_e2e_3_navegadores.txt` y `_detalle.txt` |

Además:
- **Backend:** `ruff`, sin errores; `makemigrations --check`, sin migraciones pendientes.
- **Web:** `tsc -b` y `eslint`, sin errores; `vite build` correcto.
- **App:** `flutter analyze`, sin avisos.

## Matriz de paridad

`matriz_paridad.md` tiene 55 funciones por área, con su estado en el backend, la web y la app, y el PR que cerró cada
diferencia. Cada celda se verificó contra el código del commit etiquetado.
- **No falta ninguna.** Se suman las recomendaciones (RF31), «Fotos y videos» (#70) y crear cuentas (RF34).
- **Por decisión (ESTADO.md §3):** la administración, que incluye crear cuentas, solo en la web; la verificación de
  correo por el enlace, y otras.

## Cómo se reproduce

```
git checkout evidencias-v9
```

Después se corren los comandos de CLAUDE.md §5 en cada proyecto: los de la web y la app con `TZ=UTC`.

**e2e:**
- Postgres 16, `migrate` y `seed_demo --confirmar`;
- `daphne` en el puerto 8000;
- `vite build` con `VITE_API_BASE_URL=http://127.0.0.1:8000` y `vite preview` en el puerto 4173;
- `npm run e2e`.

**Los 3 navegadores:** el mismo backend y la misma web, y Playwright desde la imagen oficial (`npm run e2e:navegadores`
dentro de ella):

```
docker run --rm --network host mcr.microsoft.com/playwright:v1.49.1-noble \
  npx playwright test --config playwright.navegadores.config.ts
```

## Agregado de V: la web sobre el develop final
Después de la etiqueta entraron dos cambios que solo tocan la web: el **#304** (el calendario del inicio se dibuja al
acercarse a la pantalla, y Lighthouse en la CI toma la mediana de 3 corridas) y el **#305** (fotos de Cloudinary
optimizadas). La suite de la web se corrió de nuevo sobre el develop final, `cb681555`:

| Suite | Pruebas | Cobertura | Archivo |
|---|---|---|---|
| Web (React + Vitest) | 1003 de 1003 | **100 % en las 4 métricas**: 2961/2961 sentencias, 2408/2408 ramas, 1209/1209 funciones y 2679/2679 líneas | `06_web_final.txt` |

El backend y la app no cambiaron desde `evidencias-v9`: `git diff 98728083 cb681555 -- Backend narino_mobile` está
vacío. Sus cifras de arriba siguen valiendo.
