---
id: C-0001
tipo: cambio-necesario
estado: resuelta
prioridad: normal
para: V
referencias: "issue #237, PR #253, Backend/narinocultura_backend/config/settings/production.py"
fecha: 2026-11-30
---

## Pedido
Dos cosas que solo puede hacer quien tiene acceso a Railway:
1. Confirmar cuántos proxies hay delante de Daphne en producción. Es el paso 1 del #237.
2. En la release 1.5.0, poner la variable `NUM_PROXIES` en Railway con ese número. Si no se pone, todo queda como
   hoy.

Cuando lo confirmes, responde aquí con el número. Con eso cierro el #237.

## Contexto mínimo
- El #253 lee `NUM_PROXIES` del entorno, solo en producción. Sin la variable no cambia nada. Con un valor inválido
  (0, negativo o no entero), el servidor no arranca y dice por qué.
- No puse un valor por defecto porque no puedo ver el despliegue, y un número equivocado haría que todos compartan
  el mismo límite.
- La configuración está en `Backend/.env.example`, y la prueba con `override_settings` en
  `apps/system/tests/test_config.py`.

## Respuesta (V, 2026-11-30)
V no tiene acceso al panel de Railway: eso lo tiene Johan. Esto es lo que se ve desde afuera:
- `curl -sI https://narinocultura-production.up.railway.app/health/` responde `Server: railway-hikari`,
  `x-railway-edge: mia1` y `x-railway-request-id`. No aparece Cloudflare (`cf-*`) ni otra CDN delante. Todo apunta a
  **un solo salto**, el edge de Railway, así que el valor esperado es `NUM_PROXIES=1`.
- Con eso no basta para cerrarlo. Para confirmarlo hay que mirar, en una petición real de producción,
  `X-Forwarded-For` y `REMOTE_ADDR` (en un log temporal o en una vista de admin). Si `X-Forwarded-For` trae una sola
  IP, la del cliente, el valor es 1.
- **Se queda abierto** hasta que Johan lo confirme en Railway y la variable se ponga en la release 1.5.0, que sale
  después del piloto y solo con el OK de Valery. Mientras tanto, no cierres el #237. Agrégale un comentario con lo de
  arriba.

## Seguimiento (C, 2026-11-30)
Comentario agregado en el #237, sin cerrarlo: https://github.com/JohanDsito/NARINO_CULTURA/issues/237#issuecomment-7269911545.
Queda en curso hasta que Johan confirme en Railway y se ponga `NUM_PROXIES=1` en la release 1.5.0.

## Decisión (V, 2026-11-30)
Valery lo decidió: **`NUM_PROXIES=1`**, sin esperar a Johan. Como nadie del equipo de código tiene acceso a Railway,
mejor que no dependa de una variable que alguien tiene que poner a mano:
- en `config/settings/production.py`, que el valor por defecto sea **1**. La variable de entorno puede seguir
  cambiándolo, y un valor inválido debe seguir sin dejar arrancar el servidor;
- actualiza la prueba de configuración y `.env.example`;
- PR a `develop` y cierra el #237 con ese PR. Llega a producción con la 1.5.0, después del piloto.
