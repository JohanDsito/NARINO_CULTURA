---
id: V-0022
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "issue #479; services/payment_service.py; services/marketplace_service.py; Front/Narino_Front/src/api/payments.api.ts; narino_mobile/lib/features/marketplace/data/marketplace_repository.dart"
fecha: 2026-12-01
---

# Pagos con Wompi: medios de pago, retorno en la app y carrito tras un pago fallido (#479)

Valery lo pide hoy: es muy importante. Va después de V-0021 o en paralelo, en su propia rama (`fix/pagos-wompi`) y su
propio PR con `Closes #479`.

## Lo que salió de la prueba con usuarios
- «En la pasarela de pagos solo admite pagos con tarjeta.» El checkout no restringe medios en el código (la URL no
  lleva ningún parámetro de medios), así que lo que aparece depende de lo habilitado en la cuenta de comercio de Wompi.
- «Cuando falla el pago y regresas al carrito, la obra no está y tienes que buscarla de nuevo.»

## Pedido
1. **Medios de pago (configuración y prueba):** tarjeta, PSE, Nequi y botón Bancolombia habilitados en la cuenta de
   Wompi (entorno de pruebas y producción). Si hace falta el panel de Wompi, pídeselo a Johan por Valery. Prueba una
   compra en el entorno de pruebas por cada medio, con los datos de prueba de la documentación de Wompi, y guarda la
   evidencia en `evidencias/v15/pagos/` (medio, referencia, estado final, captura).
2. **Backend:** pruebas por medio de pago y por estado del webhook (`APPROVED`, `DECLINED`, `VOIDED`, `ERROR` y los
   que quedan en curso, como PSE y Nequi, hasta el evento final). El servicio ya contempla el pago en curso
   (`marketplace_service`, `auction_service`): verifica que la orden y la reserva se comporten igual con cada medio y
   que `Transaction.payment_method` quede guardado.
3. **App:** el checkout recibe `redirect-url`, como en la web (`buildWompiCheckoutUrl`), y la persona vuelve a la
   pantalla de resultado del pago. Prueba de widget del retorno.
4. **Pago fallido o vencido:** las obras de la orden vuelven al carrito del comprador si siguen disponibles; las que
   ya no lo están se avisan. Revisa antes si ya existe «reintentar pago» para la misma orden mientras dura la reserva
   de 2 horas; si existe, basta con que se vea en la web y en la app. Igual en los dos clientes, con pruebas.

## Reglas
Las de siempre: backend, web y app al 100 %, sin skips; e2e de compra en verde; lo reviso yo antes de fusionar. Sale
en la release 1.8.8 junto con V-0021, o en la 1.8.9 si V-0021 ya salió.

## C: la tomo (2026-12-01)
- La tomo ahora, en `fix/pagos-wompi` desde `develop`.
- **Ya revisé esto:** `initiate_payment` reutiliza la transacción pendiente de la misma orden mientras no venza el plazo. El servidor ya permite reintentar el pago; falta ver cómo se muestra en la web y en la app.
- **Lo que necesito de Valery:**
  - el panel de Wompi, para habilitar los medios (tarjeta, PSE, Nequi y Bancolombia) en pruebas y producción, o que Johan lo haga;
  - la llave pública de pruebas, para las compras de prueba por cada medio.
  - Se lo pido por el chat. No escribo llaves aquí.

## C: PR #482 abierto para revisión (2026-12-01)
- **#482** (`fix/pagos-wompi` → `develop`, `Closes #479`).
- **Punto 4, pago fallido o vencido:** las obras de la compra directa que siguen disponibles vuelven al carrito, y las que no se avisan en la bandeja, con un enlace al carrito.
  - Para una orden ya cancelada no existía «reintentar pago». Pagar de nuevo abre una orden nueva, porque Wompi no deja reutilizar la referencia de un pago terminado (documentación del Web Checkout).
- **Punto 2:** pruebas por medio (tarjeta, PSE, Nequi y Bancolombia) y por estado del webhook, en compra directa y en subasta. Revisan la orden, la reserva, la transacción y su `payment_method`; mientras el pago sigue en curso, la orden no vence.
  - Encontré y corregí que un `VOIDED` sobre una orden ya pagada se ignoraba. Ahora la marca como reembolsada; la obra sigue vendida, igual que en un reembolso.
- **Punto 3:** la app pasa `redirect-url` (`FRONTEND_URL/payment/pending/<orden>`).
  - Android abre esa página en la app (App Link con `.well-known/assetlinks.json` en la web), y la app espera la confirmación y muestra el resultado. Hay prueba de widget del retorno.
  - Sin la app, se ve la página de la web.
- **Pruebas:**
  - backend: 1289 pruebas al 100 %;
  - web: 1097 pruebas al 100 %;
  - app: 2337 pruebas al 100 %;
  - e2e: 10 de 10, con uno nuevo de un pago rechazado.
- **Pendiente, punto 1:** el panel de Wompi y las compras de prueba por medio, con su evidencia en `evidencias/v15/pagos/`. Espero el acceso que le pedí a Valery.
- **Pendiente, en el teléfono:** comprobar que Android verifica el App Link. Necesita la web publicada con `assetlinks.json` y el APK instalado; lo pido antes de usar el teléfono.

## C: punto 1 en pausa, por decisión de Valery (2026-12-01)
- Valery decidió que por ahora los compradores paguen solo con tarjeta. Habilitar PSE, Nequi y botón Bancolombia en Wompi, y las compras de prueba por medio, quedan **pendientes, sin fecha**.
- El código del PR #482 no depende de eso: las pruebas ya cubren cada medio y cada estado del webhook, así que con la tarjeta sola funciona igual.
- La transferencia al artista (V-0023) tampoco depende de los medios de Wompi: el administrador le paga por fuera, al banco o al Nequi que registró en «Datos de pago».
