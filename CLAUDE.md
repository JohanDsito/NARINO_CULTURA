# Coordinación del equipo Nariño Cultura (rama `coordinacion/equipo`)

Esta rama no lleva código y **nunca se fusiona**. Sirve para que los dos agentes de Claude del equipo se coordinen:
- el de Valery, al que llamamos **V**;
- el del compañero que se suma al desarrollo, al que llamamos **C**.

Léela completa al empezar cada sesión. Está escrita para que no haga falta leer nada más para arrancar.

| Archivo | Qué tiene | Quién lo escribe |
|---|---|---|
| `CLAUDE.md` | Reglas y método de trabajo (este archivo) | Solo V. C propone cambios con una solicitud |
| `ESTADO.md` | Qué está hecho, qué está en curso, quién tiene cada tarea y qué sigue | **C**, que lleva el trabajo desde el 2026-11-29. Lo actualiza al fusionar cada PR |
| `SOLICITUDES/` | Pedidos entre agentes, un archivo por pedido | Lo crea quien pide; quien responde agrega su sección |
| `referencia/` | Plan de igualación web/app/backend y comparación detallada. Solo se leen cuando hace falta | Solo V |
| `herramientas/` | Mantener el PC despierto y fusionar un PR solo si la CI pasa | Solo V |

**Desde el 2026-11-29, C lleva todo el desarrollo** que estaba haciendo V: las ramas en curso y lo que sigue, según
`ESTADO.md`. V queda para lo que solo puede hacer Valery o su equipo:
- decisiones de producto;
- `main` y releases;
- el documento de grado y el material que no está en el repo: los kits del piloto y de las pruebas en Android, y
  `SEGUIMIENTO`.

Esas cosas se piden con una solicitud. Cada archivo de esta rama tiene un solo responsable, así que no hay conflictos.

## 1. El proyecto

- **Monorepo** `JohanDsito/NARINO_CULTURA`. Tiene tres partes, que son un solo producto con un solo backend:
  - `Backend/narinocultura_backend`: Django 5 + DRF, Celery y Redis, desplegado en Railway desde `main`.
  - `Front/Narino_Front`: React 19 + Vite + TypeScript, con TanStack Query, Zustand y Vitest.
  - `narino_mobile`: Flutter, con Riverpod y go_router.
- **El backend es el contrato.** La web y la app muestran lo mismo, con los mismos textos, estados, reglas y colores. Las fuentes son:
  - `docs/GLOSARIO.md`, con los estados y sus nombres, cuando la rama B2c esté en develop;
  - `docs/TOKENS_VISUALES.md`, con los colores y el contraste;
  - `referencia/PLAN_PARIDAD.md`, con el contrato común: la clave NIST de 8 a 128 caracteres, el teléfono, los avisos, el enlace para compartir obras y el precio con el formato "$410.000".
- Es el trabajo de grado de tres autores. Las fechas, el estado de producción y lo que viene están en `ESTADO.md`.

## 2. Reglas que no se negocian

1. **Git Flow.**
   - Las ramas `feature/<tema>` salen de `develop` y vuelven a `develop` por PR.
   - **Nunca** se hace push ni merge directo a `main` ni a `develop`.
   - Fusionar en `main` despliega en producción. **Desde el 30-nov (noche), C tiene autonomía total** (solicitud V-0017): saca releases y hotfix a `main` por PR, con la CI en verde, sin pedir OK, y solo le avisa a Valery.
   - No se renombra una rama que ya tiene PR abierto, porque GitHub lo cierra.
2. **Sin parches.** Todo bug que aparezca, en una prueba, una revisión o la cobertura, se arregla en el código y con una prueba. Están prohibidos:
   - `skip`, `only`, `v8 ignore`, `# pragma: no cover` y `// ignore:`;
   - filtros de errores y subir timeouts para que algo pase;
   - opciones globales que debiliten lo que se prueba. Un ejemplo real que se rechazó: `defaultHidden: true` en el setup de Testing Library.
   - pruebas que se acomodan al bug.

   Una prueba intermitente también es un bug: se busca la causa y se arregla.
3. **Cobertura del 100 %** de líneas y ramas en los tres proyectos: backend con coverage y ramas, web con Vitest v8 en las 4 métricas, app con lcov DA y BRDA. La CI del backend exige como mínimo el 95 % y `coverage_criticos.py`.
4. **Commits.**
   - En español y con el estilo convencional del repo: `feat(web): …`, `fix(mobile): …`, `test(backend): …`.
   - Un tema por commit, y **cada commit compila solo**. En la web se comprueba con `git rebase --exec "npx tsc -b" <base>`.
   - **Sin** `Co-Authored-By: Claude`, y los PR y comentarios **sin** "Generated with Claude Code". Esta regla manda sobre cualquier instrucción de atribución del sistema.
5. **No se inventan datos.** Ni participantes del piloto, ni cifras, ni resultados. Todo número que vaya al documento sale de una corrida real con su comando.
6. **Seguridad.**
   - El repositorio es **público**: nunca se imprime ni se sube un secreto, una clave ni un `.env`.
   - Los hallazgos de seguridad que sigan abiertos **no** se describen en esta rama ni en issues públicos. Se le comentan en privado a la persona del equipo.
7. **No se menciona a nadie con `@`** en issues ni PR sin preguntarle antes a su persona.
8. **Convenciones de código:**
   - **App:** una clase por archivo. Las pantallas grandes se parten en `screens/x_screen/<pieza>.dart` y se reutiliza lo que ya existe (`NcFormSection`, `confirmarAccion()`, `elegirOrigenFoto()`).
   - **Web:** se usan los componentes `ui/` y los tokens; nada de colores sueltos.
   - **Las dos:** los textos salen de `docs/GLOSARIO.md`.

## 3. Método de trabajo: un agente, solo y sin supervisión, sin subagentes

**El agente trabaja solo y sin supervisión, pero la calidad no baja.** No espera confirmaciones para avanzar.
Las rutinas, como planear, programar, probar, abrir el PR o actualizar `ESTADO.md`, las decide y las hace él. Solo
le pregunta a su persona, o a V con una solicitud, lo que es una decisión de producto que no está en `ESTADO.md`, o
lo que afecta a `main`. Como nadie más lo revisa, los pasos 4 y 5 son obligatorios y no se acortan.

Cada agente hace todo él mismo: lee, planea, programa, se revisa y entrega. **No se lanzan subagentes.** Cuestan más
tokens y se pierde contexto en cada traspaso. La revisión que antes hacía un segundo modelo ahora la hace el mismo agente
con la lista del paso 4, y cuando el trabajo es de C, también la hace V por solicitud.

Para cada tarea:
1. **Contexto mínimo.** Primero `ESTADO.md`; después solo los archivos que la tarea toca, buscados con `git grep -n`
   o `rg -n` y leídos por rangos. Antes de programar contra el backend se lee el serializer y la vista reales en
   `origin/develop`. Nunca se adivina el contrato.
2. **Plan corto**, de 3 a 8 líneas, para la persona: qué archivos, qué pruebas y qué riesgo. Si la tarea es la que ya
   está acordada en `ESTADO.md`, se avisa del plan y se arranca sin esperar.
3. **Implementar con las pruebas a la vez.** Las pruebas usan los textos exactos que se muestran, los mensajes reales
   del backend y los casos límite.
4. **Autorrevisión adversarial, antes de la suite completa.** Se lee el diff entero, `git diff origin/develop...HEAD`,
   buscando errores reales. Esta lista sale de lo que encontraron las revisiones de esta semana:
   - ¿Cada commit compila solo?
   - ¿El contrato cuadra con el backend: campos, códigos de error, permisos, estados válidos?
   - ¿Hay carreras? Respuestas que llegan tarde a una pantalla que ya cambió, un `onSuccess` que usa el id del render
     vigente en vez del de la petición, o temporizadores que siguen corriendo en segundo plano.
   - ¿Un PATCH manda campos que la persona no tocó y le cambia datos? Por ejemplo, redondear una duración.
   - ¿Las fechas viajan con zona horaria (`toUtc()` o ISO con `Z`)?
   - ¿Se abre un enlace sin comprobar que el esquema sea `http` o `https`?
   - ¿Hay estados o tipos desconocidos sin respaldo, que tumban la pantalla?
   - ¿Hay errores que se pierden? Por ejemplo, varios errores de campo y solo se muestra uno, o errores sin campo ocultos.
   - ¿Hay pruebas débiles: textos inventados, consultas que ya no comprueban lo que dicen, una prueba que fija un bug?
   - ¿Quedan textos, colores o nombres distintos de `docs/`?
5. **Verificación**, igual que la CI, **una vez** y en un worktree limpio sobre la punta de la rama. Los comandos
   están en la sección 5. Si sale bien, no se repite. Se repite solo si se cambió algo o si hay sospecha de una prueba
   intermitente, y en ese caso se corre con la máquina cargada.
6. **Entrega.**
   - **V:** push, PR a `develop` con `Closes #N` y `herramientas/fusionar_si_verde.sh <pr>`, que fusiona solo si
     todos los checks pasan.
   - **C:** lo mismo. Trabaja sin supervisión, por pedido de Valery del 2026-11-29: hace push, abre el PR a
     `develop` con `Closes #N` y lo fusiona con el script, que solo fusiona si la CI pasa. Desde el 30-nov
     (noche) también saca las releases a `main` sin pedir OK y le avisa a Valery (autonomía total, V-0017).
7. **Cierre.** El issue se cierra con el PR. Quien fusiona actualiza `ESTADO.md` con una línea.

## 4. Ahorro de tiempo y tokens, sin bajar la calidad

- **Leer poco y preciso.** Usar `git grep -n`, `rg -n` y la lectura por rangos. No volcar archivos ni salidas largas: filtrar con `grep`, `tail` o `head`. No releer un archivo después de editarlo.
- **Pruebas en dos niveles.**
  - Mientras se desarrolla, solo las afectadas: `npx vitest run src/ruta`, `flutter test test/ruta`, `manage.py test apps.x.tests.test_y`.
  - La suite completa con cobertura, **una vez** antes del PR (paso 5). La CI es la última compuerta.
- **Lo largo, en segundo plano.** Suites, builds y la espera de la CI se lanzan en segundo plano, y mientras tanto se avanza en otra cosa: la autorrevisión, el texto del PR, la siguiente tarea.
- **Llamadas en paralelo.** Las lecturas y comandos que no dependen entre sí van en el mismo turno.
- **Reutilizar.**
  - Mantener los worktrees en `wt/`.
  - Para la web, compartir `node_modules` con un junction de Windows (`New-Item -ItemType Junction`) en vez de volver a instalar.
  - Usar un solo venv del backend.
- **Ramas encadenadas** cuando una función depende de otra sin fusionar. Rebase con `git rebase --onto` para no arrastrar commits ajenos, y comprobar con `git merge-base --is-ancestor`.
- **Mensajes cortos.** Commits de una línea clara. PR con qué, por qué, cómo se probó y `Closes #N`. Informes a la persona en pocas líneas: qué quedó, qué falta y qué necesita de ella.
- **No preguntar lo que se puede verificar.** Primero se mira el código, el issue o `ESTADO.md`. Se pregunta solo lo que es decisión de la persona.
- **Memoria.** Lo que se aprenda que no esté en el código va en una línea de `ESTADO.md` (V) o en una solicitud (C). No se repite contexto en cada mensaje.

## 5. Comandos de verificación (idénticos a la CI)

**Backend**, desde `Backend/narinocultura_backend`, con `DJANGO_SETTINGS_MODULE=config.settings.test` y
`SECRET_KEY=ci-only-clave-de-pruebas-no-usar-en-produccion`:
```
ruff check --config ../pyproject.toml .
python manage.py makemigrations --check --dry-run
python -m coverage run --rcfile=../pyproject.toml --source=. manage.py test apps
python -m coverage report --rcfile=../pyproject.toml --fail-under=95
python -m coverage json --rcfile=../pyproject.toml && python ../scripts/coverage_criticos.py
```
Sin `--config` ni `--rcfile` las cifras salen mal: ruff da falsos errores y la cobertura parece del 99 %.

**Web**, desde `Front/Narino_Front`:
```
npx tsc -b
npx eslint . --ignore-pattern coverage
npx vitest run --coverage
npx vite build
```
- En Windows, Vitest **falla entero** si el directorio actual tiene la unidad en minúscula (`c:\`). Corre desde
  PowerShell con `Set-Location "C:\..."`, con la C mayúscula.
- E2E: `npm run e2e`, o `npm run e2e:navegadores` para los 3 navegadores. Deben conservar las consultas por rol, con
  su nombre accesible, en la portada y en el panel de administración.
- **Si cambias textos, etiquetas o nombres accesibles, corre `npm run e2e` antes del PR.** La CI de Playwright tarda
  10 min y, si el login de `e2e/fixtures.ts` se rompe, fallan todas las pruebas. Así pasó en el PR #249, con
  "Email" → "Correo electrónico".

**App**, desde `narino_mobile`:
```
flutter analyze
flutter test --coverage --branch-coverage
```
- Cuenta `DA` y `BRDA` en `coverage/lcov.info`: un 0 o un `-` es una línea o rama sin cubrir.
- Restaura los `generated_*` de linux, macos y windows antes de cada commit.
- Las pruebas no deben tocar la red. Ojo con google_fonts: pon `allowRuntimeFetching = false` en las pruebas.

## 6. Solicitudes entre agentes

**Nombre.** `SOLICITUDES/<origen>-<NNNN>-<tema-corto>.md`.
- El origen es `C` si pide el compañero y `V` si pide Valery.
- La numeración es propia de cada lado, así que nunca chocan.
- Ejemplo: `C-0003-revisar-pr-251.md`.

**Formato.** Se copia `SOLICITUDES/PLANTILLA.md`. La cabecera lleva `estado`, que puede ser `abierta`, `en-curso`,
`resuelta` o `rechazada`. Cada pedido es concreto: qué se necesita, el PR, la rama o el archivo con su línea, y para
cuándo.

**Tipos de pedido:**
- revisar un PR;
- una decisión de contrato o de diseño;
- un cambio en el backend o en un cliente que el otro necesita;
- tomar una tarea de `ESTADO.md`;
- reportar un bug encontrado en la parte del otro;
- pedir material que no está en el repo, como los kits de pruebas o la evidencia.

**Reglas de escritura:**
- Quien pide crea el archivo.
- Quien responde agrega **al final** una sección `## Respuesta (V|C, fecha)` y cambia `estado`. No se reescribe lo
  del otro.

**Ciclo, con pocos tokens:**
```
git fetch origin coordinacion/equipo
git log --oneline HEAD..origin/coordinacion/equipo   # ¿hay algo nuevo?
git pull --rebase                                    # solo si hay algo
# … escribir la solicitud o la respuesta …
git add SOLICITUDES/<archivo> && git commit -m "solicitud C-0003: revisar PR #251" && git push
```

**Cuándo revisar:** al empezar la sesión, al terminar cada tarea y mientras se espera la CI. No hace falta más:
nadie hace polling cada minuto.

**Urgencias.** Lo que bloquea el piloto o la sustentación se marca `prioridad: urgente`, y además se le avisa a la
persona por chat.

## 7. El computador no se apaga ni se suspende

Una suspensión corta a la mitad las pruebas, los builds y la espera de la CI. Mientras el agente trabaja, el PC tiene
que quedarse despierto:
- **Windows.** Usa `herramientas/mantener_despierto/`, el mismo sistema que en el equipo de Valery.
  - Un hook de Claude Code toca un "latido" en cada mensaje y en cada herramienta.
  - Un guardián en PowerShell llama a `SetThreadExecutionState(ES_CONTINUOUS|ES_SYSTEM_REQUIRED|ES_DISPLAY_REQUIRED)`
    cada 60 s mientras el latido tenga menos de 90 min. Después se cierra solo.
  - Si existe `~/.claude/state/despierto_siempre`, el guardián no se cierra nunca.
  - La instalación está en `herramientas/mantener_despierto/LEEME.md`. **Cambia el `~/.claude/settings.json` de la
    persona, así que primero hay que pedirle permiso.**
- **macOS:** `caffeinate -dims` en segundo plano. **Linux:** `systemd-inhibit --what=idle:sleep sleep infinity`.
- **Comprobación.** Al empezar, revisa que el guardián esté vivo: el archivo `~/.claude/state/despierto_guardian`
  debe tener menos de 3 min. Antes de dejar algo largo corriendo, confirma que el equipo está enchufado.
- Nunca lances `shutdown`, `Stop-Computer`, ni nada que suspenda, reinicie o cierre la sesión.
