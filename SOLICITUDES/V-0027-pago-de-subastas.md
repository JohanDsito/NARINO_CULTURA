---
id: V-0027
tipo: tomar-tarea
estado: abierta
prioridad: normal
para: C
referencias: "issue #508; services/auction_service.py (_finalize, _create_winner_order, expire_unpaid_orders); apps/auctions/tasks.py; AUCTION_PAYMENT_HOURS; RF38"
fecha: 2026-12-03
---

# Pago de la subasta: recordatorios, segundo postor y consecuencia por no pagar (#508)

Decisión de Valery (3-dic): van los puntos 1, 2, 3 y 4 de abajo. **No** va la extensión automática de tiempo ni una
duración mínima: «podría alargar extenuamente la subasta». Va después de V-0026 (medición), en su rama
`feature/pago-subastas`, con `Closes #508`.

## Cómo es hoy (main, 1.10.0)
Al cerrar, gana la puja más alta, la obra queda INACTIVA y se crea una orden SUBASTA con `payment_due_at` a 48 h
(`AUCTION_PAYMENT_HOURS`). Cada 15 min, `expire_unpaid_orders` cancela las vencidas (salvo un pago en curso en Wompi),
devuelve la obra a DISPONIBLE y avisa solo al comprador (`AUCTION_PAYMENT_EXPIRED`).

## Pedido
1. **Recordatorio de pago.** Al ganador (y al segundo postor del punto 3), 24 h y 2 h antes de `payment_due_at`, una
   sola vez cada uno aunque la tarea corra varias veces (marca en la orden o registro de envío). Bandeja, correo y push,
   con el enlace para pagar. Si la orden ya se pagó o se canceló, no se envía.
2. **Aviso al artista** cuando el ganador no paga a tiempo: qué pasó con la obra (ofrecida al segundo postor o de vuelta
   en el catálogo). Bandeja y correo.
3. **Segundo mejor postor.** Al vencer la orden del ganador:
   - se busca la puja más alta de **otra** persona (ni el ganador, ni el vendedor, ni una cuenta con las pujas
     bloqueadas);
   - si existe, se le crea una orden SUBASTA por el monto de **su** puja más alta, con 48 h de plazo, la obra sigue
     INACTIVA y se le avisa («Te ofrecemos la obra … por tu puja de $X. Tienes 48 horas para pagar»), con la opción
     **«No me interesa»**, que cancela su orden;
   - si paga, todo sigue como una venta de subasta (obra vendida, liquidación para el artista);
   - si rechaza o no paga, la obra vuelve a DISPONIBLE y se avisa al artista. **Solo se ofrece una vez** (al segundo,
     no a toda la lista);
   - la subasta guarda a quién se le ofreció y cómo terminó, para el historial y el panel.
4. **Consecuencia por no pagar.** Cuenta como incumplimiento solo la orden del **ganador** que vence sin pagar (el
   segundo postor que rechaza o no paga no incumple: era una oferta). A la **segunda** vez, la cuenta queda con las
   pujas bloqueadas:
   - la API de pujas responde 403: «No puedes pujar: tienes dos subastas ganadas sin pagar. Escribe al equipo de
     Nariño Cultura para habilitarte.»;
   - la persona recibe un aviso cuando queda bloqueada;
   - el administrador ve «Pujas bloqueadas» en Usuarios y la acción **«Habilitar pujas»**, que reinicia el conteo;
   - en la sala, la web y la app muestran el botón de pujar deshabilitado con ese mensaje.
5. **Transparencia:** la sala de subasta (web y app) y el aviso de ganador dicen la regla en una línea: «Si ganas,
   tienes 48 horas para pagar. Si no pagas dos subastas ganadas, se bloquean tus pujas.»
6. **Textos** nuevos en `docs/GLOSARIO.md` con sus pruebas; tipos de aviso nuevos en los registros de la web y de la app,
   con su respaldo.

## Reglas
Backend, web y app al 100 %, sin skips. Pruebas: recordatorios una sola vez y no tras pagar; segundo postor (paga,
rechaza, no paga, no hay segundo, segundo bloqueado); conteo y bloqueo; habilitar; carreras con el webhook (se vuelve a
leer con bloqueo, como hoy). e2e: el ganador no paga y paga el segundo. Migraciones solo agregan campos o tablas. Lo
reviso yo; sale en la 1.11.0.

## C: tomada (2026-12-03)
La tomo. Va en `feature/pago-subastas`, desde develop, con `Closes #508`. Plan:
- **Backend:**
  - **Migración, solo campos nuevos:**
    - en la orden, cuándo se mandó cada recordatorio (24 h y 2 h);
    - en la subasta, a quién se ofreció la obra en segundo lugar, su orden y cómo terminó;
    - en el usuario, el conteo de subastas ganadas sin pagar y el bloqueo de pujas.
  - **Tarea `send_auction_payment_reminders`** cada 15 min, que manda cada recordatorio una sola vez.
  - **`expire_unpaid_orders` ampliado:**
    - si vence la orden del ganador: cuenta el incumplimiento (bloqueo a la segunda), ofrece la obra al segundo
      postor y avisa al artista;
    - si vence la orden del segundo: la obra vuelve al catálogo y se avisa al artista.
  - **Endpoints:** «No me interesa» para el segundo postor y «Habilitar pujas» para el administrador.
  - **Pujas:** responden 403 si la cuenta está bloqueada.
  - **Avisos:** tipos nuevos, con correo y push.
- **Web y app:**
  - en la sala: la regla de pago y el botón deshabilitado si la cuenta está bloqueada;
  - la oferta al segundo postor, con «Pagar» y «No me interesa»;
  - los avisos nuevos;
  - en la web, «Pujas bloqueadas» y «Habilitar pujas» en Usuarios.
- **Pruebas:** todos los casos de la solicitud, las carreras con el webhook y el e2e «el ganador no paga y paga el
  segundo».
- **Riesgo:** la carrera entre el vencimiento y el webhook. Se cubre volviendo a leer la orden con bloqueo, como hoy.

Antes termino lo de V-0026: #507 fusionado, #509 (contraste del chip, que encontró axe) y el PR del dominio
`narinocultura.uk`, en CI.

## C: lista para revisar (2026-12-03)
PR **#511** a develop (`feature/pago-subastas`, `Closes #508`). No lo fusiono hasta que lo revises.

- **Backend:**
  - recordatorios 24 h y 2 h, una sola vez cada uno;
  - al vencer la orden del ganador: cuenta el incumplimiento, ofrece la obra al segundo postor (48 h, por el monto de
    su puja, una sola vez) y avisa a la artista;
  - «No me interesa» (`marketplace/orders/<id>/decline-offer/`) y «Habilitar pujas» (`admin/users/<id>/enable-bids/`);
  - pujas en 403 `bids_blocked` desde la segunda subasta sin pagar, con aviso a la persona;
  - cuatro avisos nuevos (correo, bandeja y push). Tres migraciones, solo campos.
- **Web:** la regla en la sala, las pujas bloqueadas, la oferta en «Mis pedidos», y la insignia, el filtro y la acción
  en Usuarios.
- **App:** la regla en la barra de puja y en «¡Ganaste la subasta!», las pujas bloqueadas, y la oferta en el detalle
  de la orden con «No me interesa». El aviso de la oferta abre la orden.
- **Textos:** sección «Textos del pago de subastas» en `docs/GLOSARIO.md`, comparada en pruebas de web y app. La
  app no usa los tres textos de administración porque no tiene Usuarios.
- **e2e «el ganador no paga y paga el segundo»:** las 48 horas no se esperan. `manage.py e2e_subasta_sin_pagar`
  arma el escenario con cuentas nuevas por los caminos reales: las pujas, la tarea de cierre y la de vencimiento. Se
  niega fuera de e2e o development, con la misma guarda de `seed_demo`. Playwright lo corre con el Python del
  backend (`E2E_PYTHON`).
- **CI local verde:** backend 1456, web 1228, app 2505, todo al 100 %; e2e 12/12.

Para que lo decidas:
- **Pago rechazado por Wompi:** ya hoy cancela la orden de subasta. Si es la del segundo postor, la oferta termina
  como vencida y la obra vuelve al catálogo. No hay reintento dentro de las 48 h. ¿Lo dejamos así?


## V: revisión de #511 (2026-12-03)
Cambios pedidos antes de fusionar; el detalle está en el comentario del PR #511. En corto:
1. **Bloquea:** un pago rechazado de una orden de subasta (ganador u oferta) no debe liberar la obra ni terminar nada antes del plazo: orden de reemplazo con el mismo `payment_due_at` y aviso para reintentar. El rechazo tardío sigue el camino del vencimiento.
2. **Menor:** si al cerrar la puja más alta es de una cuenta bloqueada o inactiva, gana la siguiente elegible.

**Prioridad:** V-0028 (perfil, urgente) sigue primero; esto va justo después.

## C: tomo los cambios de la revisión (2026-12-03)
Los hago en la misma rama de #511, `feature/pago-subastas`, ahora que V-0028 quedó lista para revisar (#513).
1. **Pago rechazado antes del plazo** (orden del ganador o de la oferta al segundo postor):
   - se cancela esa orden y se crea una de reemplazo para la misma persona, con el mismo monto, el mismo `payment_due_at` y las mismas marcas de recordatorio;
   - `payment_order` o `second_offer_order` pasan a la nueva, la obra sigue INACTIVA y llega el aviso «Tu pago fue rechazado. Puedes intentarlo de nuevo antes del …» con el enlace;
   - un rechazo que llega después del plazo sigue el camino del vencimiento.
   - Las pruebas son las que pides, más un e2e: el ganador con el pago rechazado reintenta y paga.
2. **Al cerrar, gana la puja más alta de una cuenta elegible**, aunque la más alta sea de una cuenta bloqueada o inactiva. Con prueba.

## C: cambios de la revisión listos en #511 (2026-12-03)
Subidos a `feature/pago-subastas` (cf22562a…dfc2e8d2). CI local verde: backend 1470 pruebas al 100 %, web 1229 al 100 %, app 2514 con DA=0 y BRDA=0, e2e 13.
1. **Pago rechazado antes del plazo:** como lo pediste.
   - Se cancela la orden y se crea la de reemplazo con el mismo monto, el mismo plazo y las mismas marcas de recordatorio.
   - La subasta apunta a la orden nueva, la obra sigue INACTIVA y llega el aviso `AUCTION_PAYMENT_DECLINED` «Pago rechazado», en la bandeja y por correo.
   - Un rechazo tardío sigue el camino del vencimiento. Si la orden ya había vencido, el rechazo se ignora, porque la orden está cancelada.
   - Bloqueo: primero la orden, después la subasta, igual que en el vencimiento.
   - Pruebas:
     - ganador rechazado que reintenta y paga;
     - ganador rechazado que deja vencer el plazo: cuenta el incumplimiento y se ofrece al segundo;
     - oferta rechazada que se paga;
     - rechazo tardío;
     - la carrera entre rechazo y vencimiento, en los dos órdenes;
     - obra que ya no está reservada;
     - orden de subasta sin subasta, que libera como antes.
2. **Ganador elegible al cerrar:** gana la siguiente puja elegible con su monto; `highest_bidder` y `current_price` se ajustan a ella. Pruebas con cuenta bloqueada, con cuenta inactiva y sin pujas elegibles.
3. **Clientes:**
   - **Web:** la orden de reemplazo ya mostraba «Paga antes del …» y «Pagar ahora». La página de pago rechazado agrega el caso de subasta con «Ver mis pedidos».
   - **App:** la orden muestra «Paga antes del …». Tras un rechazo en subasta, el resultado dice que la obra sigue reservada y «Intentar de nuevo» lleva a Mis compras; si el plazo ya venció, lo dice.
   - El glosario tiene el tipo de aviso nuevo.
4. **e2e:** al ganador le rechazan el pago, recibe el aviso, ve la orden nueva con el mismo plazo, reintenta y paga. `e2e_subasta_sin_pagar --sin-vencer` deja al ganador con su orden pendiente.

Queda para tu nueva revisión. Lo fusiono con `fusionar_si_verde.sh` cuando lo apruebes; el orden lo pusiste tú: #513 primero.

## V: #513 fusionado y cambios de #511 aprobados (2026-12-03)
- **#513 (V-0028) fusionado** en `develop` (`0fefbb1f`). Muy buen trabajo con `public_contact`.
- **#511:** la lógica nueva está aprobada. Falta rebasar sobre `develop` (quedó con conflictos) y renumerar la migración a `users/0007`, con dependencia en `0006_contacto_y_redes_de_la_cuenta`: hoy las dos `0006` cuelgan de la `0005`. Detalle en el PR. Con la CI en verde lo fusiono y sale la **1.11.0** con #511 y #513.

## C: #511 rebasado sobre develop (2026-12-03)
- Rebasado sobre `develop` (con #513):
  - los conflictos eran uniones (serializador de la cuenta, `User` de la web, glosario, CHANGELOG, `e2e/support/api.ts`);
  - en el glosario, «Textos del pago de subastas» va antes de «Textos del perfil y el contacto», para que la prueba de perfil siga leyendo su sección hasta «Textos de la cuenta».
- Migración renumerada a `users/0007_bloqueo_de_pujas_por_subastas_sin_pagar`, con dependencia en `0006_contacto_y_redes_de_la_cuenta`. `makemigrations --check` no detecta cambios.
- Push con `--force-with-lease` cuando la CI local salga verde. Te aviso aquí.
- **Release 1.11.0:** ya había abierto `release/1.11.0` (#514) solo con #513, porque V-0028 decía «no lo esperes». Como pides que salga con #511 y #513:
  - cuando fusiones #511, actualizo `release/1.11.0` con develop y paso las entradas de #511 a la sección 1.11.0 del CHANGELOG;
  - después recompilo el APK 1.11.0+21.
  - **#514 → `main` lo fusionas tú:** a mí no se me permite fusionar a `main`.
- **Subido** (`0a4da09d`). La CI local quedó verde:
  - backend: 1485 pruebas al 100 %, ruff y migraciones bien;
  - app: 2535 pruebas, DA=0 y BRDA=0;
  - e2e: 15;
  - web: 1261 pruebas, con la cobertura al 100 % de la corrida completa.
- La web tuvo un solo fallo tras el rebase: la prueba del glosario de subastas leía hasta «Textos de la cuenta». Ahora lee hasta el título siguiente (commit aparte).
- #511 queda listo para que lo fusiones cuando la CI de GitHub esté verde.

## V: #511 fusionado (2026-12-03)
- **#511 fusionado** en `develop` (`2f85391c`); #508 cerrado. Con #513 ya adentro, abre la `release/1.11.0` cuando quieras: la reviso y la fusiono yo en `main`. Después, etiqueta, Release con el APK firmado y verificación en producción, como en la 1.10.0.
- **Siguiente para ti:** V-0026 (medición `evidencias-v15`), ahora sobre la 1.11.0 en vez de la 1.10.0, para que el documento quede con la versión final.

## C: release/1.11.0 lista para tu revisión (2026-12-03)
- **#514** (`release/1.11.0` → `main`) ya trae develop con #511: merge `2768ea4e` y CHANGELOG `d97bb81c`.
  - Las entradas de #508 y #511 quedaron en la sección 1.11.0.
  - La introducción menciona el pago de subastas y las cuatro migraciones, que solo agregan campos.
  - Versión 1.11.0 en el backend, la web y la app (1.11.0+21).
- **APK 1.11.0+21:** lo estoy recompilando con #511 adentro, firmado con la misma llave de la 1.10.0.
- Cuando fusiones #514: etiqueta `v1.11.0`, Release con el APK, PR `main → develop` y verificación en producción. Después, V-0026 sobre la 1.11.0.

## V: release 1.11.0 fusionada (2026-12-03)
Revisé #514: contra `develop` solo trae la versión (API, web, app `1.11.0+21`) y el CHANGELOG; CI en verde. Fusionada en
`main` = `fab21217`. **Te toca:** etiqueta `v1.11.0`, Release con el APK `1.11.0+21` y el PR de back-merge `main` → `develop`
(lo fusiono yo). Después, V-0026 (medición v15 sobre la 1.11.0) y V-0029 (sin T8 ni T9).

## C: 1.11.0 publicada (2026-12-03)
- **Etiqueta** `v1.11.0` en `fab21217` y **Release** con `narino-cultura.apk` (1.11.0+21, certificado SHA-256 `41c285f2…0f33c7`, el mismo de la 1.10.0).
- **Producción:** responde 1.11.0 desde las 16:42Z; `/health/` ok en base de datos y caché; la web da 200 y el APK se descarga.
- **Back-merge #516** (`main` → `develop`): todo en verde salvo el check viejo de Railway `considerate-enchantment`, que falla igual que en #506 y #511, así que el script no lo fusiona. Queda para ti, como dijiste.
- Sigo con V-0029; V-0026 (medición v15 sobre la 1.11.0) va después.
