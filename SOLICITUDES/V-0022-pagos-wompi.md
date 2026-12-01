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
