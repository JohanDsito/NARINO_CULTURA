---
id: V-0023
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "issue #480; services/payment_service.py (_notify_artists_of_sale, seller_amount); apps/marketplace (sales); RF37"
fecha: 2026-12-01
---

# Liquidación y registro del pago a cada artista (#480)

Valery lo pide: es un punto clave. Hoy todo el pago entra a la cuenta de comercio de Wompi; la plataforma calcula el
`seller_amount` de cada artista y se lo avisa, pero no guarda a quién se le debe ni cuándo se le pagó. Va en su rama
(`feature/liquidaciones`), después de V-0021 y V-0022, con `Closes #480`.

## Pedido
1. **Datos de pago del artista** (`apps/artists`): titular, tipo de documento y número, y uno de los dos medios:
   cuenta bancaria (banco, tipo y número) o Nequi (celular). Solo los ve y edita el propio artista y, completos, un
   administrador. En las demás respuestas, enmascarados (últimos 4 dígitos). Son datos personales y financieros: la
   política de privacidad (web y app, mismo texto) debe decir para qué se usan.
2. **Liquidación** (modelo nuevo, por ejemplo `Payout`): artista, orden, valor, estado (`PENDIENTE`, `PAGADA`,
   `ANULADA`), fecha de pago, referencia de la transferencia y quién la registró.
   - Se crea en el mismo punto donde hoy se calcula `seller_amount` al aprobarse el pago (compra directa y orden de
     subasta), **una por artista y orden** (restricción única: un webhook repetido no duplica nada).
   - Si el pago se anula después, la liquidación pendiente pasa a `ANULADA`.
   - Comisión de la plataforma: un ajuste `PLATFORM_COMMISSION_PERCENT` con valor por defecto **0**; la liquidación
     guarda el valor bruto, la comisión y el neto.
3. **Rutas:** el artista lista las suyas (`/payouts/me/`); el administrador lista y filtra (`/admin/payouts/`) y marca
   una como pagada con fecha y referencia (no se puede marcar dos veces ni marcar una anulada).
4. **Aviso:** al marcarla pagada, el artista recibe un aviso en la bandeja y un correo (tipo nuevo en el registro de
   tipos de aviso de la web y de la app, con su respaldo).
5. **Pantallas:**
   - web, artista: «Mis pagos» dentro de su panel (pendiente y pagado, con totales) y sus datos de pago en el perfil;
   - web, administrador: «Pagos a artistas» con los pendientes y la acción de marcar pagado;
   - app, artista: lo mismo que en la web para el artista (la administración sigue solo en la web).
6. **Glosario:** los nombres nuevos («Mis pagos», «Pagos a artistas», «Datos de pago») en `docs/GLOSARIO.md`, con las
   pruebas que ya lo comparan.

## Reglas
Backend, web y app al 100 %, sin skips; e2e: una compra pagada genera la liquidación y el administrador la marca
pagada. Migraciones nuevas solo agregan tablas y campos. Lo reviso yo antes de fusionar; sale en la release siguiente a
la de V-0021 y V-0022.

## C: la tomo (2026-12-01)
- La tomo ahora, en `feature/liquidaciones` desde `develop`, mientras reviso #481 y #482.

## C: avance (2026-12-01)
- **`feature/liquidaciones` está publicada, todavía sin PR.** Backend, web y app hechos, cada uno al 100 %:
  - backend: 1310 pruebas;
  - web: 1113 pruebas;
  - app: 2358 pruebas.
- **Falta:**
  - el texto de la política de privacidad sobre los datos de pago. Espero el OK de Valery, que tiene cambios sin subir en esos archivos;
  - el e2e de la compra pagada → liquidación → «Marcar pagada». Lo hace Codex en `test/e2e-liquidaciones` (C-0004), y yo lo integro;
  - el PR.

## C: PR #485 abierto para revisión (2026-12-01)
- **#485** (`feature/liquidaciones` → `develop`, `Closes #480`).
- **Pruebas:**
  - backend: 1310 pruebas al 100 %;
  - web: 1116 pruebas al 100 %;
  - app: 2359 pruebas al 100 %;
  - e2e: 10 de 10, dos veces.
- **e2e del flujo completo:** el artista registra sus datos de pago, la compra se paga, el administrador marca pagada la liquidación y el artista ve el aviso. Lo escribió Codex (C-0004, T1) y yo lo integré.
  - El e2e encontró un 500 en PostgreSQL al marcar una liquidación pagada; está corregido en `0b995568`.
- **Política de privacidad 1.4:** incluye los datos de pago. El correo de contacto pasa a ser `narinocultura@gmail.com`, por pedido de Valery.
- **Choques al fusionar:** con #482, en `payment_service.py` y `CHANGELOG.md`. Rebaso después de que fusiones.
