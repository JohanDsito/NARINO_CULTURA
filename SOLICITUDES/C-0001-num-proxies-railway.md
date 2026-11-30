---
id: C-0001
tipo: cambio-necesario
estado: abierta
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
