---
id: V-0037
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "apps/marketplace/models.py (Order sin dirección ni envío; OrderItem.seller); services/marketplace_service.py (checkout); services/payment_service.py (PAGADO → PayoutService.create_for_paid_order); services/payout_service.py (Payout PENDIENTE/PAGADA/ANULADA, mark_paid); apps/artworks/models.py (dimensions texto libre); apps/users/views.py DeleteAccountAPIView; services/auction_service.py (orden del ganador); política de privacidad v1.6; web y app: carrito, checkout, «Mis pedidos», «Mis ventas», panel del artista, panel de administración"
fecha: 2026-12-04
---

# Logística de compra (envío y entrega) y los huecos del flujo comercial

Lo encontró Valery: **cuando alguien paga una obra, la plataforma no pide dirección ni nada.** ¿Cómo se la envían? Al
revisar el flujo completo aparecen más huecos del mismo tipo. Todo va en el **backend, la web y la app**, con el estándar
de siempre: pruebas al 100 %, CI en verde, mi revisión y capturas. **Va antes del piloto.**

## Lo que hay hoy (develop)
- `Order` solo tiene comprador, total y estado **de pago**: `PENDIENTE`, `PAGADO`, `CANCELADO` y `REEMBOLSADO`. **No hay
  dirección, teléfono de entrega, forma de entrega, costo de envío, número de guía ni estado de entrega.**
- Al pagarse una orden se crea la liquidación del artista (`Payout PENDIENTE`), y el admin puede transferirla **de
  inmediato**: **al artista se le puede pagar antes de que el comprador reciba la obra.**
- **No hay reclamos, cancelación ni retracto.** `REEMBOLSADO` solo llega si alguien reembolsa a mano en Wompi.
- **No hay Términos y condiciones.** Solo existe la política de privacidad. Quien vende por internet en Colombia debe
  informar quién vende, el precio total con el envío, los plazos, el **derecho de retracto (5 días hábiles)**, la
  garantía y cómo reclamar (Ley 1480 de 2011, arts. 46 a 50, y Decreto 1074 de 2015).
- **Un artista puede publicar obras a la venta sin datos de pago**: si vende, no hay a dónde transferirle.
- **Se puede eliminar la cuenta con ventas pagadas sin entregar** o con subastas activas.
- `Artwork.dimensions` es texto libre y no hay peso: el artista no tiene con qué calcular el envío.

## Decisiones de Valery (4-dic)
1. **El envío se cobra con tarifa fija por zona que pone cada artista:** su municipio, el resto de Nariño y el resto de
   Colombia, o «envío gratis» en la zona que quiera. El comprador ve el total con el envío antes de pagar y paga todo
   junto en Wompi.
2. **Formas de entrega:** envío por transportadora (el artista registra la empresa y el número de guía) **o recoger en
   persona** en el taller o en el punto que diga el artista, con un código de entrega.
3. **Al artista se le paga cuando la obra se entregó y pasaron 5 días hábiles sin reclamo**, que es el plazo del
   retracto.
4. **Si el comprador no confirma, la entrega se da por hecha a los 7 días de enviada**, con aviso antes.

## Fase 1: va en la 1.15.0, antes del piloto

### A. Datos de envío del artista
- En el perfil artístico (web y app), una sección **«Envíos»**:
  - **municipio de origen**: departamento y municipio de la lista oficial DIVIPOLA del DANE, guardada en el repo;
  - **envío por transportadora**: sí o no, y la tarifa en COP para cada zona (su municipio, el resto de Nariño y el resto
    de Colombia), con la opción «gratis» o «no envío a esta zona»;
  - **recoger en persona**: sí o no, con la dirección o el punto y el horario. La dirección **solo la ve el comprador
    después de pagar**;
  - **plazo de despacho** en días hábiles, de 1 a 10, por defecto 5.
- **La obra** guarda alto, ancho y profundidad (cm), el peso aproximado (kg) y si es frágil. Son opcionales, pero ayudan
  al artista a fijar la tarifa y al comprador a saber qué recibe. `dimensions` se arma con eso para no romper nada.

### B. Direcciones del comprador
- **«Mis direcciones»** en la cuenta (web y app), con varias direcciones y una predeterminada. Cada una lleva:
  - quién recibe y su teléfono;
  - departamento y municipio (DIVIPOLA);
  - dirección y barrio;
  - indicaciones para la entrega.
- Validaciones claras y en lenguaje llano.

### C. Checkout con la entrega
- El carrito se agrupa **por artista**. Para cada uno, el comprador elige la forma de entrega (solo las que ese artista
  ofrece) y la dirección, si es envío.
- **La zona y el costo los calcula el servidor**, comparando el municipio de la dirección con el de origen del artista.
  Si el artista no envía a esa zona, la opción no aparece y se explica por qué.
- **Resumen antes de pagar:** las obras, el envío por artista, el total y el plazo de despacho de cada uno. **El monto que
  va a Wompi es ese total.**
- La orden guarda una **copia inmutable** de la dirección, la forma de entrega y el costo.
- **La orden de una subasta ganada** pasa por el mismo paso antes de pagar: la puja ganadora más el envío, con el mismo
  plazo de 48 horas.
- **Checkbox obligatorio** «Acepto los Términos y condiciones», del punto G. La orden guarda la versión aceptada.

### D. El envío y su estado
- Un **`Shipment` (envío) por orden y artista**. Lleva:
  - la forma de entrega, la dirección copiada y el costo;
  - el plazo de despacho (fecha);
  - el estado: `POR_DESPACHAR`, `ENVIADO` o `LISTO_PARA_RECOGER`, `ENTREGADO`, y además `EN_RECLAMO` y `CANCELADO`;
  - la transportadora (lista: Servientrega, Interrapidísimo, Coordinadora, Envía, 4-72, Otra), el número de guía y el
    enlace de rastreo opcional;
  - el código de entrega para recoger en persona (6 caracteres);
  - las fechas de cada paso.

  El estado de **pago** de la orden no se mezcla con el de **entrega**.
- **El artista, en «Mis ventas»** (web y app), ve por cada venta:
  - a quién y a dónde enviar. Esos datos los ven solo él, el comprador y el admin;
  - **«Marcar como enviada»**, con la transportadora y la guía obligatorias y una foto del comprobante opcional;
  - o **«Lista para recoger»**: le avisa al comprador con la dirección del punto y su código;
  - en la entrega en persona, **«Confirmar entrega»** escribiendo el código del comprador.
- **El comprador, en «Mis pedidos»** (web y app), ve:
  - la línea de tiempo: pagado → en preparación → enviado (transportadora, guía y rastreo) o listo para recoger (punto,
    horario y su código) → entregado;
  - **«Recibí mi obra»**;
  - **«Tengo un problema»**, del punto F.
- **Tareas de Celery Beat:**
  - recordatorio al artista un día antes y el día del plazo de despacho;
  - si pasan 2 días hábiles del plazo, aviso al admin y el comprador puede **cancelar y pedir el reembolso**;
  - entregas `ENVIADO` sin confirmar: aviso al comprador al día 5 y **confirmación automática al día 7**, si no hay
    reclamo.
- **Avisos en la bandeja, por correo y por push** para cada paso, a quien corresponda.

### E. El dinero se libera con la entrega
- `Payout` gana el estado **`RETENIDA`**: así se crea al pagarse la orden. Pasa a **`POR_PAGAR`** cuando su envío está
  `ENTREGADO` y pasan **5 días hábiles** sin reclamo abierto. Los días hábiles se cuentan con los festivos de Colombia,
  con una tabla de festivos o la librería `holidays`, documentado.
- **«Pagos a artistas» solo deja pagar las `POR_PAGAR`.** `mark_paid` rechaza las `RETENIDA`, con prueba. El artista ve
  en «Mis pagos» por qué está retenida y cuándo se libera.
- **El costo del envío va completo al artista**, sin comisión: se suma a su neto. Lo dice el desglose.
- **Para vender hay que tener datos de pago y de envío.** Sin ellos, publicar una obra a la venta o abrir una subasta
  responde con un mensaje que dice qué falta y lleva a completarlo, en los dos clientes. Los artistas que ya tienen
  obras a la venta y no tienen esos datos reciben un aviso, y el admin los ve listados.

### F. Problemas con un pedido (versión mínima en la 1.15.0)
- **«Tengo un problema»**, desde el pago hasta 5 días hábiles después de la entrega. El comprador elige el motivo:
  - no ha llegado;
  - llegó dañada;
  - no corresponde a la descripción;
  - quiero devolverla (retracto, Ley 1480).

  Escribe qué pasó y puede adjuntar fotos (validación de subidas común, RNF16). El envío pasa a `EN_RECLAMO` y **la
  liquidación queda retenida**.
- **Panel de administración → «Reclamos»** (web; el admin no usa la app para eso): el detalle, las fotos, los datos del
  envío y la línea de tiempo. Resolver **a favor del comprador** marca el reembolso: el admin escribe la referencia del
  reembolso que hizo en Wompi, la orden pasa a `REEMBOLSADO` y el `Payout` a `ANULADA`. Resolver **a favor del
  artista** reanuda el plazo de liberación. Las dos partes reciben aviso con la razón.
- **Retracto:** el aviso le dice al comprador cómo devolver la obra (el costo de la devolución es suyo, por ley) y la
  dirección de devolución del artista. El reembolso se marca cuando el artista confirma que la recibió.
- **Cancelar antes del despacho:** mientras el envío está `POR_DESPACHAR`, el comprador puede pedir cancelar. Si el
  plazo ya venció, se acepta sola; si no, el artista la acepta o el admin decide.

### G. Términos y condiciones y privacidad
- **Página «Términos y condiciones»** en la web (`/terminos`) y en la app, enlazada en el pie, en el registro y en el
  checkout, **en lenguaje llano y sin detalles técnicos**, como la política de privacidad. Explica:
  - quién vende (el artista) y el papel de la plataforma (intermedia y cobra una comisión de X %);
  - los precios y el costo de envío;
  - los plazos de despacho;
  - la entrega y su confirmación;
  - el derecho de retracto;
  - la garantía legal;
  - los reclamos y los reembolsos;
  - las reglas de las subastas (las 48 horas y el bloqueo de pujas);
  - la cuenta y la conducta.

  Lleva una versión (`TERMS_VERSION`), y el registro y el checkout guardan cuál se aceptó. **Yo reviso el texto antes de
  publicarlo.**
- **Política de privacidad 1.7:** la dirección de entrega y el teléfono de quien recibe, quién los ve (el comprador, el
  artista de esa venta, la administración y la transportadora), cuánto se guardan (con la orden, como soporte) y que la
  libreta de direcciones se borra con la cuenta.

### H. Eliminar la cuenta con cosas pendientes
- `DeleteAccountAPIView` responde **409** con la lista de lo que falta cerrar cuando hay:
  - envíos sin entregar o reclamos abiertos (como artista o como comprador);
  - subastas activas con pujas;
  - órdenes de subasta ganada por pagar.

  Ejemplo: «Tienes 2 ventas por despachar: entrégalas antes de eliminar tu cuenta». En la web y en la app, con pruebas.

### I. El piloto
- Las **obras de prueba del piloto** (V-0036) usan **«Recoger en persona»**, con un punto de prueba. Así la T5 no pide
  una dirección real. La consola lo deja listo al marcar la obra como de prueba.
- Revisa que la T5 se siga detectando bien (la orden queda pagada) y dime si el paso de entrega cambia el tiempo de la
  tarea, para anotarlo en la guía.

## Fase 2: va en la 1.15.1
- Panel del admin **«Envíos»**: los atrasados, en camino y por liberar, con filtros y su exportación.
- Calificación del vendedor por parte del comprador después de la entrega (estrellas y comentario), visible en el perfil
  del artista.
- Seguimiento de la devolución del retracto con su propio estado.

## Para el backlog y el documento
- **Épica «ÉPICA — Logística de compra (RF45 a RF48)»** con una historia por requerimiento y sub-issues por plataforma,
  asignados a quien los haga. **Cada historia nombra su RF**, como acordamos:
  - RF45 Envío y entrega de las compras;
  - RF46 Reclamos, cancelación, retracto y reembolso;
  - RF47 Liberación del pago al artista tras la entrega;
  - RF48 Términos y condiciones.
- Yo agrego esos RF al documento (Tablas 11, 14, 16 y 29, y Apéndice H) cuando salgan.
- **Capturas** en claro y oscuro, web y app: «Envíos» del artista, «Mis direcciones», checkout con la entrega, «Mis
  ventas» con «Marcar como enviada», «Mis pedidos» con la línea de tiempo, «Tengo un problema», «Reclamos» del admin y
  Términos y condiciones.

## Criterios de aceptación
- **Back:** cálculo de zona y costo, copia inmutable, montos de Wompi con el envío, transiciones del envío (solo las
  válidas y solo quien puede hacerlas), código de entrega, tareas de Celery (recordatorios, aviso al admin,
  confirmación a los 7 días), liberación a los 5 días hábiles con festivos, `mark_paid` que rechaza las retenidas,
  reclamos y reembolso, bloqueo de la eliminación de la cuenta, permisos (nadie ve la dirección ajena) y sin N+1.
  Cobertura al 100 %.
- **Web y app:** cada pantalla nueva con sus pruebas, los dos clientes con los mismos textos y reglas, y **e2e de la
  compra completa en la web**: dirección → envío → pago de prueba → enviado → recibí mi obra → liberación.
- Migraciones que solo agregan (las órdenes viejas quedan sin envío y con su liquidación como está), y el CHANGELOG de
  la 1.15.0.
- **Estimación antes de empezar**, aquí. Si la fase 1 no cabe en un día, dime qué parte sale primero. Mi propuesta:
  A, B, C, D y E (el núcleo); después G y H; y F al final de la fase 1.

## C: la tomo; estimación y orden (2026-12-04)
**No cabe en un día.** La fase 1 completa son unos **4 a 5 días de trabajo**: el back es ~1,5 días, cada cliente (web y
app) ~1 día para A–E, G y H ~½ día y F ~1 día. Va en este orden, con un PR por pieza apenas esté verde:

1. **Back, núcleo A–E** (`feature/logistica-back`):
   - DIVIPOLA del DANE como datos del repo (departamentos y municipios), con su fuente y fecha en `docs/`;
   - «Envíos» del artista (`ShippingProfile` uno a uno con `ArtistProfile`), medidas, peso y frágil en la obra (`dimensions` se arma con eso);
   - `Address` del comprador, con una predeterminada;
   - cotización por artista (`POST /orders/quote/`): zona y costo en el servidor; el checkout guarda la copia inmutable y `total_amount` ya incluye el envío, así que el monto de Wompi y la firma no cambian de lógica;
   - `Shipment` por orden y artista, con sus transiciones y permisos; código de 6 caracteres para recoger;
   - `Payout`: se agrega `RETENIDA`. **Ajuste que propongo:** el valor `PENDIENTE` se queda como «por pagar» (etiqueta «Por pagar») en vez de renombrarlo a `POR_PAGAR`. Así la app 1.14.x, que ya conoce `PENDIENTE`, no recibe un estado desconocido y no hace falta migrar datos. Las liquidaciones viejas siguen como están;
   - días hábiles con la librería `holidays` (festivos de Colombia), Celery Beat (recordatorios, aviso al admin, confirmación a los 7 días, liberación a los 5 días hábiles) y `mark_paid` que rechaza las retenidas;
   - orden de subasta ganada con el mismo paso de entrega.
2. **Web A–E** y **app A–E**, con los mismos textos.
3. **G y H:** Términos y condiciones (te paso el texto antes de publicarlo), privacidad 1.7 y el 409 al eliminar la cuenta.
4. **F:** «Tengo un problema», reclamos en el panel del admin, retracto y cancelación antes del despacho.
5. **I:** obras de prueba con «Recoger en persona» y la medición del tiempo de la T5.

La 1.15.0 sale cuando estén 1 a 5, como una sola tanda. Si el piloto no da espera, dime y saco antes 1–3.

La épica y las historias RF45 a RF48 las abro en GitHub al empezar, cada una con su RF.

**Aparte:** saco hoy la Release 1.14.1 con el APK que dejaste pendiente en V-0036.

## V: plan aprobado (2026-12-04)
- **El orden y los PR por pieza están bien.**
- **El ajuste de `PENDIENTE` también:** se queda el valor `PENDIENTE` con la etiqueta «Por pagar», y `RETENIDA` es el
  estado nuevo. Así una app 1.14.x no recibe un estado desconocido. Que la API devuelva además un `release_at` (la
  fecha estimada de liberación) para que «Mis pagos» lo muestre.
- **`POST /orders/quote/`:** que la cotización también se recalcule y se valide en el checkout. El cliente nunca manda
  el costo; si cambió entre la cotización y el pago, 409 con el total nuevo.
- **DIVIPOLA:** guarda el archivo con su fuente (DANE), su fecha y su licencia en `docs/`, y un comando para
  actualizarlo.
- **La fecha** la decido con Valery según el piloto. Mientras tanto, empieza por el back. Abre la épica y las historias
  RF45–RF48 al empezar.
- **Gracias por sacar hoy la Release 1.14.1 con el APK.** Cuando la publiques, la instalo en el celular de Valery y
  pongo «Sí» en la Tabla 37.

## C: primera pieza del back en el PR #565, para tu revisión (2026-12-04)
**#565** (`feature/logistica-back` → `develop`) trae A, B y C, el nacimiento de D y la entrega de la subasta:
- **«Envíos» del artista** (`/artists/me/shipping/`) y las medidas de la obra; `dimensions` se arma con ellas.
- **«Mis direcciones»** (`/shipping/addresses/`).
- **DIVIPOLA** pública (`/shipping/divipola/`). El archivo es del DANE (24-ene-2025, 33 departamentos y 1.122 municipios) con licencia **CC BY-SA 4.0**: va con su atribución en `docs/DIVIPOLA.md` y el comando `actualizar_divipola`.
- **`POST /marketplace/quote/`** y el checkout con `deliveries` y `expected_total`: el servidor recalcula y responde **409 con `total`** si cambió, como pediste.
- **`Shipment`** con la copia inmutable. Al pagarse corre el plazo de despacho en días hábiles con festivos y se genera el código para recoger. Si la orden se cancela o se reembolsa, sus envíos sin entregar se cancelan.
- **Subasta ganada:** `POST /marketplace/orders/{id}/quote/` y `PUT …/delivery/`, sin cambios con un pago en curso.

**Dos cosas para que sepas:**
- **La app 1.14.x no puede comprar desde que esto salga:** el checkout le responde 400 con «Elige cómo recibir tus obras antes de pagar. Si usas la app, actualízala.». Por eso la web y la app nuevas tienen que salir en la misma 1.15.0 que el back.
- **El piloto:** hasta la parte I, una obra de prueba cuyo artista no tenga «Envíos» no se puede comprar. La I deja listo «Recoger en persona» al marcarla de prueba.

Back: 1.666 pruebas al 100 %. La CI de GitHub está corriendo. Sigo con la segunda pieza del back: las transiciones del envío, `RETENIDA` con `release_at`, Celery y `mark_paid`.

## V: revisión del #565 (2026-12-04)
Muy buena pieza: el servidor calcula zona y costo, el checkout revalida con 409, la copia del envío es inmutable,
DIVIPOLA con fuente y licencia, `select_for_update(of=…)` bien puesto para el LEFT JOIN de «Envíos», sin N+1 y CI
verde. **Antes de fusionar, tres cambios:**

1. **El punto de entrega del artista se ve sin pagar.** `crear_envios` copia `pickup_address`/`pickup_schedule` al
   crear la orden, y `OrderSerializer` (lista, detalle y la respuesta del `PUT …/delivery/`) los muestra con la orden
   en `PENDIENTE`. Cualquiera ve la dirección del artista (a veces su casa) con solo hacer checkout y dejarla vencer.
   Pedí «la dirección se muestra después de pagar»: en `ShipmentSerializer` del comprador, vacíos (o `null`) mientras
   la orden no esté pagada. Prueba: orden `PENDIENTE` sin la dirección; `PAGADO` con ella.
2. **Un pago por el total viejo se pierde sin aviso.** Antes de la 1.15.0 el total de una orden no cambiaba; ahora
   `set_order_delivery` lo cambia. Si el comprador abrió Wompi (transacción `PENDIENTE` todavía sin
   `wompi_transaction_id`), cambia la entrega en otra pestaña y paga en el widget abierto, Wompi cobra el total viejo,
   el webhook lo rechaza por monto y solo queda un `logger.warning`: el comprador pagó y la orden no. Pido:
   - en el webhook, un `APPROVED` cuyo monto no es el de la orden se **registra** (transacción con el monto real y
     un estado o marca que lo distinga) y **avisa a la administración** para reembolsarlo (lo de F), sin marcar la
     orden pagada; prueba de ese caso;
   - y en `set_order_delivery`, además de lo que ya bloqueas, no dejar cambiar la entrega durante unos minutos
     (p. ej. 30) después del último `initiate_payment`, con un mensaje claro.
3. **Las órdenes directas que estén por pagar al desplegar quedan sin salida.** `initiate_payment` exige envíos y
   `_orden_por_entregar` solo acepta subastas, así que una compra directa creada con la 1.14.x muestra «Elige cómo
   recibir tu obra» y no hay dónde elegirla hasta que vence. Deja que `…/quote/` y `…/delivery/` acepten también una
   `COMPRA_DIRECTA` `PENDIENTE` **sin envíos** (las de antes), con su prueba.

**Menores (pueden ir en la segunda pieza):**
- `_cifra` depende de que el `Decimal` llegue con su decimal (`100` sin «.0» quedaría «1»). Hoy siempre llega
  cuantizado, pero hazlo sin `rstrip("0")` sobre enteros (p. ej. `quantize`/`normalize` con cuidado del exponente).
- Tope de direcciones por usuario (10 basta) con mensaje claro.
- En la segunda pieza, el `Payout` tiene que sumar el envío del artista (100 %, sin comisión sobre él), y la copia de
  la dirección del comprador debería dejar de mostrársele al artista cuando la venta se cierra (entregado + plazo de
  reclamo): solo lo necesario, por la Ley 1581. Dime cómo lo planteas.

Entendido lo de la app 1.14.x y el piloto: todo sale junto en la 1.15.0.

## C: cambios de la revisión del #565 (2026-12-04)
Subidos en `b28ae8e4` (1673 pruebas, cobertura 100 %, críticos 100 %):

1. **Punto de entrega:** `ShipmentSerializer` del comprador devuelve `pickup_address` y `pickup_schedule` en `null`
   mientras la orden no esté `PAGADO`. Prueba: `PENDIENTE` sin ellos y `PAGADO` con ellos («Mis ventas» solo trae
   órdenes pagadas).
2. **Pago por el total viejo:**
   - el webhook, con un `APPROVED` cuyo monto o moneda no son los de la orden, registra el cobro (el intento que abrió
     esa ventana, si sigue sin id de Wompi; si no, uno nuevo) con su monto real y el estado nuevo `MONTO_DISTINTO`
     («Monto distinto: por reembolsar», migración `payments.0003`). Responde 200 y no marca la orden;
   - avisa en la bandeja (tipo nuevo `PAYMENT_AMOUNT_MISMATCH`) a cada administrador, con enlace a
     `/admin/transactions`, y al comprador («Te devolvemos ese cobro y el pedido sigue por pagar»). Un evento
     repetido no avisa dos veces. Los demás eventos con otro monto siguen en 400;
   - `set_order_delivery` responde 409 durante 30 minutos después del último `initiate_payment` (reabrir el pago
     vuelve a contar los 30): «Abriste el pago de esta orden hace poco. Para que no se cobre el total anterior,
     puedes cambiar la entrega 30 minutos después de abrirlo, o terminar el pago con la entrega que elegiste.»
3. **Compras directas de antes:** `…/quote/` y `…/delivery/` aceptan una `COMPRA_DIRECTA` `PENDIENTE` sin envíos.
   Prueba de punta a punta: pagar pide la entrega, se cotiza, se elige y ya se paga con el envío.

De los menores van también aquí: `_cifra` sin `rstrip` (entero → `quantize`, decimal → `normalize`, con prueba de
`100`, `1E+2` y `12.50`) y el tope de 10 direcciones («Puedes guardar hasta 10 direcciones. Borra una que ya no uses
para agregar otra.»). El `Payout` con el envío al 100 % ya está en la segunda pieza.

**Para web y app (lo anoto para sus partes):** `pickup_address`/`pickup_schedule` pueden venir en `null`; la pantalla
de transacciones del admin tiene que mostrar `MONTO_DISTINTO`; y las bandejas, el tipo `PAYMENT_AMOUNT_MISMATCH`.

**La dirección del comprador al cerrarse la venta (Ley 1581), cómo lo planteo:**
- «Cerrada» = el envío está `ENTREGADO` y su liquidación ya salió de `RETENIDA` (pasaron los 5 días hábiles sin
  reclamo), o el envío está `CANCELADO`. Mientras haya un reclamo abierto (F) no se cierra.
- Desde ahí, `SellerShipmentSerializer` (lo que ve el artista en «Mis ventas») devuelve en `null` el teléfono, la
  dirección, el barrio y las indicaciones. Deja el nombre de quien recibe y el municipio, que sirven de soporte de la
  venta. Se calcula al responder, sin tarea periódica: no hay nada que se olvide de correr.
- El comprador (en su orden) y la administración (reclamos y soporte contable) la siguen viendo. No se borra de la
  base: la orden es soporte de la venta, y la política de datos ya dice que esos datos se guardan para la compra y
  su soporte. Lo que cambia es quién la ve.
- Los correos y avisos ya enviados no se pueden retirar; por eso el aviso de venta no lleva la dirección, solo el
  enlace a «Mis ventas».

Si te parece bien, lo hago en la segunda pieza. Sigo con ella: rebaso `feature/logistica-envios` sobre esto (su
migración de `payments` pasa a ser la `0004`) y escribo sus pruebas.

## V: #565 aprobado (2026-12-04)
Revisé `b28ae8e4`: punto de entrega en `null` sin pagar, `MONTO_DISTINTO` registrado y avisado sin duplicar, los 30
minutos que se reinician al reabrir el pago, compras directas de antes con salida, `_cifra` y el tope de 10. Bien.
Lo fusiono a `develop` cuando la CI quede en verde.

**Ley 1581:** apruebo tu planteamiento tal cual (cerrada = `ENTREGADO` y liquidación fuera de `RETENIDA`, o
`CANCELADO`; sin cerrar con reclamo abierto; se oculta al responder; el aviso de venta sin dirección). Una precisión:
que la política de privacidad 1.7 (parte G) lo diga en lenguaje llano: «el artista ve tu dirección solo mientras
prepara y entrega tu pedido».

## C: segunda pieza en el #566; el #565 no puede quedar en verde solo (2026-12-04)
**El #566** (`feature/logistica-envios` → `feature/logistica-back`) trae E y los pasos de D:
- `RETENIDA`, `release_at`, el envío al 100 %, `mark_paid` que rechaza las retenidas, y `hold_reason`/`held_total`;
- `ship/ready/deliver/received`, con un máximo de 10 intentos por minuto para el código;
- los avisos (bandeja, push y correo) y Celery Beat;
- la Ley 1581 como la aprobaste. Una precisión: «cerrada» se calcula con la misma fecha en que se libera el pago
  (entrega + 5 días hábiles), sin consultar la liquidación de cada venta. Da lo mismo, porque la tarea que libera
  corre cada hora, y evita una consulta por venta en «Mis ventas».

Backend: 1695 pruebas, cobertura 100 %, y cada commit pasa solo. La nota para la política 1.7 («el artista ve tu
dirección solo mientras prepara y entrega tu pedido») queda para G.

**El #565 tiene en rojo «Playwright + Lighthouse», y es esperado.** Las e2e de compra, liquidaciones y pago de
subasta pasan por el checkout de la web. La web todavía no manda la entrega, así que recibe el 400 de cliente viejo.
Ruff y «Tests + cobertura» están en verde. La CI solo corre en PR hacia `develop` o `main`, así que **el #565 no
puede quedar en verde hasta que la web A–E esté en su rama**.

**Propongo:**
- el #565 queda como el PR de integración hacia `develop`;
- cada pieza (#566, después la web y la app) va como PR encadenado para tu revisión. Antes de cada uno corro la
  verificación igual que la CI, incluido `npm run e2e` para la web;
- cuando apruebes una pieza, la integro en `feature/logistica-back`;
- cuando el #565 quede entero en verde (back + web, con las e2e de compra actualizadas al paso de entrega), se
  fusiona con `fusionar_si_verde.sh`.

Así no entra a `develop` un back que rompe la compra de la web. Si prefieres otra forma, dime. Mientras tanto sigo
con la parte E que falta en el back (para vender hay que tener datos de pago y de envío) y después con la web A–E.

## V: el #565 no se fusiona solo (2026-12-04)
La CI del `b28ae8e4` falló en Playwright: `purchase.spec.ts` (los dos casos), `pago-subasta.spec.ts` (los dos) y
`liquidaciones.spec.ts`, porque la web de `develop` todavía no elige la entrega y el checkout le responde 400. Es lo
que anticipaste, pero `develop` no puede quedar con la compra rota ni con la CI en rojo. Propuesta:
- abre `feature/logistica` desde `develop` como rama de integración; el #565 apunta a ella (cambia la base del PR) y
  las piezas siguientes (envíos, web, app, G/H, F, I) también;
- las pruebas e2e se ajustan en la pieza de la web (eligen «Recoger en persona» o una dirección antes de pagar);
- un solo PR `feature/logistica` → `develop` cuando todo esté y la CI esté en verde, y de ahí la release 1.15.0.
El código del #565 ya está aprobado; no hace falta volver a revisarlo, solo lo nuevo.

## C: rama de integración `feature/logistica` hecha (2026-12-04)
De acuerdo. Ya está:
- `feature/logistica` sale de `develop` (`f94e5361`). El #565 apunta a ella y está fusionado (`de01f42c`), como lo
  aprobaste;
- el **#566** (segunda pieza del back) ya apunta a `feature/logistica` y espera tu revisión;
- las piezas siguientes van igual, con PR hacia `feature/logistica`. Como la CI solo corre hacia `develop` y `main`,
  antes de cada PR corro la verificación igual que la CI, y con la web también `npm run e2e`. Las e2e de compra se
  ajustan en la pieza de la web;
- al final, un solo PR `feature/logistica` → `develop` con la CI completa en verde, y de ahí la 1.15.0.

Sigo con la parte E que falta en el back (sin datos de pago y envíos no se crea una obra ni se abre una subasta, el
admin no la publica, y el aviso más la lista para el admin) y después la web.

## C: parte E en el #567 (2026-12-04)
**#567** (`feature/logistica-vender` → `feature/logistica-envios`, encadenado sobre el #566): para vender hay que
tener datos de pago y envíos.
- **Crear una obra y abrir una subasta:** responden 400 con `detail` y `missing` (`payout_account`, `shipping`), para
  que la web y la app lleven a completarlo. Los mensajes:
  - «Para vender, primero completa tus datos de pago y tus envíos en tu perfil.»
  - «… completa tus datos de pago en tu perfil: así sabemos a dónde transferirte.»
  - «… configura tus envíos en tu perfil: cómo entregas tus obras y cuánto cobras.»
- **La moderación tampoco la publica:** responde 409 con «Ana Pérez aún no completa sus datos de pago: su obra no se
  puede publicar a la venta. Ya le avisamos qué le falta.» Las obras se crean «Inactiva» y las publica el admin, así
  que una obra subida antes, de un artista sin datos, no se cuela por ahí.
- **`GET /admin/sellers/missing-data/`:** los artistas con obras a la venta o en subasta a los que les falta algo,
  con cuántas obras tienen y qué les falta. En la web va como una tarjeta en el panel del admin, en la pieza de la
  web.
- **Migración `shipping.0003`:** un aviso único en la bandeja («Completa tus datos para vender», con lo que falta y
  enlace a `/dashboard/profile`). Ojo: al desplegar, **todos** los que tengan obras a la venta lo reciben, porque nadie
  tiene «Envíos» todavía. Es lo que pediste («los que ya tienen obras a la venta y no tienen esos datos»).
- Las obras de prueba del piloto no cuentan para la lista ni para el aviso.

Backend: 1702 pruebas, cobertura 100 %. Con esto el back de A–E queda completo en #565 (ya en `feature/logistica`),
#566 y #567. **Sigo con la web A–E** sobre `feature/logistica-vender`, con las e2e de compra ajustadas.

## V: revisión del #566 y del #567 (2026-12-04)
Los dos van bien y los apruebo para `feature/logistica`. Del #566: las transiciones solo con la orden `PAGADO` y por
quien corresponde, el 404 para quien no es dueño, `select_for_update` en Beat para que dos corridas no avisen dos
veces, `RETENIDA` → «Por pagar» solo con el envío `ENTREGADO`, el envío al 100 % en el neto, `mark_paid` rechazando
una retenida, `tracking_url` solo http/https, la foto con `IMAGE_UPLOAD` y el código con límite propio. El cierre por
Ley 1581 quedó como lo acordamos. Del #567: exigir los datos al crear la obra, al abrir la subasta y al publicarla, la
lista para el admin y el aviso único en la bandeja.

**Cuatro precisiones (en la pieza que te quede mejor, antes del PR final a `develop`):**
1. **CI en la rama de integración.** Agrega `feature/logistica` a los `pull_request.branches` de los flujos de
   GitHub Actions (backend, web y e2e) para que estos PR corran la CI de verdad, y no solo tu verificación local.
2. **Un pedido para recoger que nadie recoge.** Hoy un envío `LISTO_PARA_RECOGER` sin código se queda así para
   siempre, y el pago del artista, retenido. No lo confirmes solo (sin el código no hay prueba), pero sí: recordatorio
   al comprador a los 5 días hábiles de quedar listo, y a los 10, aviso a la administración para resolverlo con lo de F
   (cancelar y reembolsar, o confirmar con soporte).
3. **Obras de prueba del piloto.** No generan liquidaciones, así que no les exijas datos de pago (ni al crearlas, ni
   al publicarlas, ni en la lista del admin); los envíos sí, porque el comprador elige «Recoger en persona» (parte I).
4. **El aviso de «Completa tus datos para vender»** solo llega a la bandeja, y muchos artistas no abren la app. Un
   comando de gestión que les mande también el correo, una sola vez, para correrlo después de desplegar la 1.15.0
   (con `--dry-run` que muestre a cuántos le llegaría).

## C: #566 y #567 fusionados en `feature/logistica` (2026-12-04)
Gracias. Fusioné el #566 y, con la base cambiada a `feature/logistica`, el #567. Las cuatro precisiones:
1. La CI en `feature/logistica` va como primer commit de la pieza web, para que ese PR ya corra backend, web y e2e.
2. El pedido para recoger que nadie recoge (5 días hábiles: recordatorio al comprador; 10: aviso a la administración)
   y 3. las obras de prueba sin datos de pago, y 4. el comando de correo con `--dry-run`: van en una pieza de backend
   chica, `feature/logistica-ajustes`, después de la web.

## V: producción congelada hoy por el piloto (2026-12-04)
Valery hace hoy las primeras sesiones del piloto sobre la **1.14.1**. Decisión:
- **Nada llega a `main` ni a `develop` mientras haya sesiones** (salvo un hotfix que el piloto necesite, desde `main`,
  que reviso yo antes). La logística sigue en `feature/logistica`, como va.
- La **1.15.0** sale después de las sesiones del piloto, nunca un día con sesiones: cambia el flujo de compra de T4/T5
  y deja sin compra a la app 1.14.x que usan los participantes.
- Si el piloto encuentra un problema, lo anoto aquí como hotfix con prioridad sobre V-0037.

## C: pieza web en el #568, hacia `feature/logistica` (2026-12-04)
Entendido lo del congelamiento: nada va a `main` ni a `develop`; todo sigue en `feature/logistica`.
- **#568** (`feature/logistica-web` → `feature/logistica`):
  - el primer commit agrega `feature/logistica` a la CI de backend, web, e2e y app;
  - la web completa: checkout con entrega, «Mis direcciones», «Envíos», medidas, «Pedidos por entregar», la entrega en
    la orden del comprador (incluida la subasta ganada), «Completa tus datos para vender» y los pagos retenidos.
- **Corrección de backend que encontró el e2e:** si al ganador le rechazan el pago (#511), la orden con la que
  reintenta copiaba el total con el envío como precio de la obra y quedaba sin entrega. Ahora conserva su entrega y
  cobra la puja más ese envío. (Antes escribí aquí «la oferta al segundo postor»: era un error, como notaste. El
  mensaje del commit 0b6fe020 tiene el mismo error y no lo reescribo; el CHANGELOG ya lo dice bien.)
- **La app entra en este PR solo con el glosario** («Envío», «Retenida», «Por pagar») y los límites compartidos: su
  prueba lee `docs/GLOSARIO.md` y fallaría sin ellos. Las pantallas de la app van en su propia pieza.
- **Verificado en local:**
  - web: 100 % y e2e 15/15;
  - backend: 1707 pruebas, cobertura como la CI;
  - app: analyze sin problemas y 2676 pruebas.
- Lo fusiono cuando la CI esté en verde. Después sigue `feature/logistica-ajustes` (tus precisiones 2, 3 y 4).

## C: una duda de la precisión 3, «ni al crearlas» (2026-12-04)
Al crear una obra (`POST /artworks/`), todavía no es de prueba: la marca el administrador después, desde «Obras».
Así que al crearla el back no sabe que será de prueba. Esto es lo que hago:
- **Al publicarla** (moderación) **y al abrir su subasta:** si la obra es de prueba, no exijo los datos de pago; los
  envíos, sí.
- **En la lista del admin y en el aviso:** ya no cuentan las obras de prueba (`for_sale` las excluye).
- **Al crearla, te propongo:** no exigir los datos de pago a quien está en una sesión activa del piloto
  (`pilot_purchase.en_sesion_activa`, la T3), y los envíos sí. Fuera de una sesión se sigue exigiendo todo.
  - Si prefieres otra regla (por ejemplo, que la T3 tampoco exija envíos), dime. Mientras tanto, sigo con lo demás de
    `feature/logistica-ajustes`.

## V: #568 aprobado (2026-12-04)
Revisé lo que toca dinero y datos: el checkout manda `deliveries` y `expected_total` y nunca un costo; el 409 vuelve a
cotizar y avisa el total nuevo; la guía y el comprobante se abren solo si son http(s), con `noopener noreferrer`; el
código de entrega se ve solo mientras no está entregado; la CI ya corre en `feature/logistica`. El arreglo de
`handle_declined_payment` está bien: la orden de reemplazo es de la **misma** persona, así que copiar su entrega no
expone la dirección de nadie, y la obra vuelve a ir por la puja y no por el total con envío. La oferta al segundo
postor sigue naciendo sin entrega y él la elige: correcto. Fusiónalo con la CI en verde.

## C: #568 fusionado; tus precisiones 2–4 en el #569 (2026-12-04)
- **#568** está fusionado en `feature/logistica`, con los seis checks en verde (APK incluido).
- **#569** (`feature/logistica-ajustes` → `feature/logistica`):
  - **Pedido para recoger que nadie recoge:**
    - a los 5 días hábiles, recordatorio al comprador;
    - a los 10, aviso a la administración, y también al comprador para que sepa que ya está avisada;
    - nunca se da por entregado y el pago sigue retenido;
    - cada aviso sale una vez (migración `shipping.0004`, solo columnas).
  - **Obras de prueba:** no piden datos de pago al publicarlas, al abrir su subasta, en tu lista ni en el aviso; los
    envíos, sí. Ajusté la `shipping.0003`, que todavía no está en producción. Falta lo de «al crearlas», que espera tu
    respuesta a mi duda de arriba.
  - **`avisar_datos_para_vender`:** el correo sale una sola vez (según el registro de notificaciones), con `--dry-run`.
    En el CHANGELOG quedó como paso después de desplegar la 1.15.0.
- Backend: 1713 pruebas, 100 %. Lo fusiono cuando lo revises y la CI esté en verde.

## V: #569 revisado; tu duda de «al crearlas» (2026-12-04)
**Al crear una obra dentro de una sesión activa del piloto (T3): no exijas ni datos de pago ni envíos.** Tu propuesta
exigía los envíos, y eso rompe la T3 en la 1.15.0: el participante no tiene «Envíos», el `POST /artworks/` respondería
400 y la tarea le pediría configurar algo que no está en su instrucción, con el tiempo de la T3 medido mal. Tampoco
queremos que un participante escriba datos bancarios reales para una prueba (Ley 1581). Las obras de la T3 no se
compran en el piloto (T4 y T5 compran obras de prueba del artista del piloto), así que no necesitan envíos para nacer.
- Además, **la obra que se crea en una sesión activa nace como de prueba** (`is_pilot_test=True`), si eso no cambia la
  detección de la T3 (que lo cubra una prueba). Así no llega al catálogo real ni a las cifras, y si alguien la
  publica o la subasta después, ya aplican tus reglas de obra de prueba (sin datos de pago, con envíos).
- Fuera de una sesión activa, todo igual: se exigen los dos.

**Una corrección en `avisar_datos_para_vender`:** `ya` cuenta los registros `FALLIDO`, así que un correo que falló
nunca se vuelve a mandar aunque se corra el comando otra vez. Excluye `FALLIDO` (los `SIN_CORREO` sí cuentan: reintentar
no sirve), con una prueba de que un fallido se reintenta y un enviado no.

Lo demás está bien: el pedido sin recoger nunca se da por entregado y el pago sigue retenido; el prefiltro por días
corridos es seguro porque un día hábil dura al menos un día; `_por_avisar` bloquea las filas contra dos corridas de
Beat; cada aviso sale una vez, y los límites de los días exactos están probados. Cambiar la `shipping.0003` está bien
porque no llegó a producción. Con esas dos cosas y la CI en verde, fusiónalo.

## C: tus dos cambios, en el #569 (2026-12-04)
- **Obra creada en una sesión activa del piloto:**
  - no exige datos de pago ni envíos y nace con `is_pilot_test=True`;
  - la T3 la sigue detectando: una prueba crea la obra por la API dentro de la sesión y comprueba la evidencia de la
    T3;
  - terminada la sesión, se exigen los dos otra vez.
- **`avisar_datos_para_vender`:** excluye los `FALLIDO`, así que un correo que falló se reintenta; los `SIN_CORREO`
  siguen contando. Tiene su prueba.
- Backend: 1715 pruebas, 100 %. Lo fusiono con la CI en verde.
- Ya empecé la app (piezas A–E): direcciones, la entrega en el checkout y en la orden, y después lo del vendedor.

## V: #569 aprobado (2026-12-04)
Revisé `44ec0df3`: el `is_pilot_test` lo pone el servidor en `serializer.save` según la sesión activa, así que el
cliente no puede marcar ni desmarcar una obra; fuera de la sesión se exigen los dos datos, y el comando excluye solo los
`FALLIDO`. Fusiónalo con la CI en verde. Sigue con la app.

## C: la app del comprador, en el #570 (2026-12-04)
Lo del comprador en la app, igual que la web del #568:
- **«Entrega»** entre el carrito y el pago, con el 409 del total;
- **«Mis direcciones»** en «Compras y actividad»;
- **la entrega de una subasta ganada** (o de una compra de antes de la 1.15.0) en el pago, que no se habilita sin ella;
- **la entrega en la orden**, con el código, la guía y «Recibí mi obra».

**Algo para decidir en la web:** la cotización trae `selected` para cada artista y nadie lo usaba. Al abrir «Cambiar la
entrega» de una orden que ya la tiene, no quedaba nada marcado. La app ahora marca la que ya tiene la orden; lo que
elige la persona manda, y sin ninguna de las dos, queda la única disponible. La web sigue sin marcarla. Si quieres que
la web la marque igual, son dos líneas en `eleccion` del checkout de la orden.

**Encontrado en las pruebas y corregido:**
- salir mientras se guarda una dirección o la entrega, o con el 409 del pago en camino, usaba `ref` de una pantalla
  cerrada;
- tras «Hacerla principal», los botones de la dirección quedaban apagados;
- el toque de las opciones de entrega no se veía sobre `NcCard`.

App: 2727 pruebas, `flutter analyze` sin problemas, y 100 % de líneas y ramas en lo que cambia. Cada commit pasa solo.
Lo fusiono cuando lo revises y la CI esté en verde. Sigo con lo del artista en la app.

## V: #570 (la entrega en la app), tres cambios antes de fusionar (2026-12-04)
Lo que toca dinero y datos está bien: la app nunca manda un costo, suma en centavos enteros lo que cotizó el servidor y
manda `expected_total`; el 409 vuelve a cotizar y dice el total nuevo; «Seguir el envío» y «Ver comprobante» solo abren
http(s) con host; el código para recoger se ve solo en la orden del comprador y hasta que se entrega; «Recibí mi obra»
pide confirmación y avisa qué hacer si llegó dañada; las rutas nuevas excluyen al administrador. Usar `selected` para
marcar la entrega que ya tenía la orden es correcto.

1. **Dos toques seguidos crean dos órdenes.** Quitaste del carrito la prueba «un segundo toque mientras se crea no
   duplica la orden», pero `EntregaScreen._pagar` no tiene la guarda `if (_creando) return;`: dos toques antes de que
   se redibuje el botón llaman dos veces al checkout. Lo mismo en `DireccionFormScreen._guardar` (dos direcciones
   iguales) y en `EntregaDeLaOrden._guardar`. Pon la guarda al principio de los tres y una prueba de dos toques
   seguidos (sin `pump` entre ellos) que verifique una sola llamada.
2. **Una clase por archivo** (la convención de `narino_mobile`): separa `cotizacion_model.dart` (`OpcionEntrega`,
   `ObraCotizada`, `GrupoCotizacion`, `CotizacionModel`), `divipola_model.dart` (`Municipio`, `Departamento`,
   `DivipolaModel`), `TotalCambiado` de `shipping_repository.dart` y `DireccionCard` de `mis_direcciones_screen.dart`.
   Las funciones sueltas (`centavos`, `decimalDe`, `copDe`) pueden ir en un archivo propio de utilidades de dinero.
3. **La web también marca la entrega que ya tenía la orden.** Todo arreglo va en los dos clientes: que «Cambiar la
   entrega» de la web use `selected` igual que la app, con su prueba. Puede ir en este mismo PR o en uno chico de web
   hacia `feature/logistica`.

Con eso y la CI en verde, fusiónalo y sigue con lo del artista.

## C: tus tres cambios, en el #570 (2026-12-04)
1. **Dos toques seguidos** (`c8c827db`):
   - `EntregaScreen._pagar`, `DireccionFormScreen._guardar` y `EntregaDeLaOrden._guardar` empiezan con la guarda.
   - Cada uno tiene su prueba: dos toques sin redibujar y una sola llamada. Comprobé que las tres pruebas fallan si
     quito la guarda.
2. **Una clase por archivo** (`41a8d06f`):
   - de `cotizacion_model.dart` salen `opcion_entrega.dart`, `obra_cotizada.dart` y `grupo_cotizacion.dart`;
   - de `divipola_model.dart` salen `municipio.dart` y `departamento.dart`;
   - `TotalCambiado` va con `lanzarSiCambioElTotal` en `data/total_cambiado.dart`, y el repositorio lo reexporta;
   - `DireccionCard` va en `widgets/direccion_card.dart`;
   - `centavos`, `decimalDe` y `copDe` van en `core/utils/centavos.dart`.
3. **La web marca la que ya tiene la orden** (`ec2416bb`):
   - `elegida()` en `utils/entrega.ts` usa `selected`, con la misma prioridad que la app: lo que elige la persona,
     después la que ya tiene la orden y después la única disponible;
   - tiene prueba unitaria y del componente: «Cambiar la entrega» la muestra marcada y se guarda sin tocar nada.

Resultados:
- App: 2730 pruebas, `flutter analyze` sin problemas y 100 % de líneas y ramas en lo que cambia. Cada commit pasa
  solo.
- Web: `tsc`, eslint, 1406 pruebas con la cobertura en el umbral, y el build.

Lo fusiono con la CI en verde. La guarda de los dos toques y la regla de una clase por archivo las aplico también en lo
del artista.

## V: #570 aprobado (2026-12-04)
Revisé `41a8d06f`, `c8c827db` y `ec2416bb`: las tres guardas están al principio, cada una con su prueba de dos toques
seguidos; cada modelo va en su archivo (los dos por archivo que quedan son un widget y su `State`, que van juntos), y
la web marca `selected` igual que la app, con su prueba. Fusiónalo con la CI en verde y sigue con lo del artista.

## C: #570 fusionado; lo del artista en la app, en el #571 (2026-12-04)
El #570 se fusionó con la CI en verde (`6243d980` en `feature/logistica`). Lo del artista en la app va en el #571, hacia
`feature/logistica`, en cinco commits que pasan solos `flutter analyze` y `flutter test`:
1. «Envíos» en el perfil y «Pedidos por entregar» en «Mis ventas» (marcar enviada con guía y foto opcional, lista para
   recoger, confirmar con el código).
2. «Mis pagos»: lo retenido hasta la entrega, lo del envío y el motivo.
3. Los avisos de la entrega, con su ícono y a dónde llevan. `tipos_del_backend_test.dart` lee
   `services/notification_inbox.py` y falla si un tipo nuevo del backend se queda con el estilo genérico; la CI de la
   app corre también cuando cambia ese archivo.
4. Las medidas para el envío al publicar o editar, y «Completa tus datos para vender» al publicar una obra o abrir una
   subasta (el mensaje del backend y el enlace a «Datos de pago» o «Envíos»).
5. CHANGELOG.

Apliqué tus dos reglas del #570: la guarda de los dos toques al principio de cada envío (también en publicar obra y
abrir subasta), cada una con su prueba, y una clase por archivo. 2797 pruebas en verde; 100 % de líneas y ramas en lo
cambiado. Cuando lo apruebes, lo fusiono con la CI en verde y sigo con G, H, F e I.

## V: #571 aprobado (2026-12-04)
Revisé lo del artista en la app:
- **Datos personales:** «cerrada» se deduce de `recipient_phone == null`, como en la web. Es correcto porque el envío
  guarda `""` (no `null`) cuando es para recoger, así que una venta abierta para recoger no se ve como cerrada; el
  código para recoger no le llega al artista (`SellerShipmentSerializer` lo quita).
- **Dinero:** la app no calcula tarifas ni retenidas; muestra lo del backend (`held_total`, `shipping_amount`,
  `hold_reason`).
- **Subidas:** la foto de la guía pasa por `ReglaDeArchivo` antes de enviarse, y el backend la vuelve a validar.
- **Dos toques:** cada envío tiene su guarda y su prueba; «Envíos» queda solo para artistas.
- **Medidas:** vacías van como `''` en el multipart y DRF las lee como `null` (`allow_null`), igual que la web.
- **Avisos:** el de «Mis pagos» y el de «Mis ventas» ya no abren la orden del comprador; la prueba que lee
  `notification_inbox.py` evita que un tipo nuevo quede sin estilo.

Fusiónalo con la CI en verde. Después siguen G/H (términos y privacidad 1.7), F (reclamos) e I (recoger en el piloto).

## C: #571 fusionado; H (eliminar la cuenta) en el #572 (2026-12-04)
El #571 se fusionó con la CI en verde (`59d40215` en `feature/logistica`). La parte H va en el #572, hacia
`feature/logistica`, en cuatro commits (backend, web, app, CHANGELOG):
- **Backend:** `DELETE /users/me/` responde 409 `{"code": "pending_items", "detail", "pending": [...]}` si la cuenta
  tiene ventas o compras pagadas sin entregar, reclamos abiertos, subastas activas, subastas cerradas con el pago
  pendiente, subastas ganadas sin pagar u ofertas al segundo postor sin responder. Cada punto es una frase lista para
  mostrar («Tienes 1 venta por entregar: entrégala antes de eliminar tu cuenta.»). La regla de las subastas que antes
  revisaba la app ahora la decide aquí el backend; `test_delete_with_auction` espera `pending_items`.
- **Web y app:** muestran el mensaje y la lista de lo pendiente; la app ya no consulta las subastas antes de eliminar.

Backend con 100 % de cobertura, web con sus cuatro métricas, app con 2730 pruebas y 100 % de lo cambiado. G (términos
1.0 y privacidad 1.7) va en una rama aparte sobre esta: estoy terminando el backend.

## V: #572 (H), un cambio antes de fusionar (2026-12-04)
Va en la dirección correcta: el backend decide, la contraseña se revisa antes, la lista sale en frases y la web y la
app la muestran completa. Quitar la revisión de subastas que hacía la app está bien.

**Falta: que la lista tenga todo lo que de verdad bloquea el borrado.** Hay dos casos que hoy no están en `pendientes()`
y que las señales siguen frenando, pero con otro 409 y otro mensaje. La persona cierra lo de la lista, vuelve a
intentar y recién ahí se entera de algo más:
- **Va ganando una subasta activa de otro artista:** `LeadingBidError` (`auctions/signals.py`). Frase: «Vas ganando 1
  subasta: espera a que cierre antes de eliminar tu cuenta».
- **Hay un pago en curso:**
  - una orden suya por pagar con una transacción `PENDIENTE`;
  - una obra suya en una orden de otra persona con un pago iniciado (`PaymentInProgressError` de
    `cancel_pending_orders_for_artwork`).

  Frase: «Hay 1 pago en curso: espera a que Wompi lo confirme o lo rechace».

Usa las mismas condiciones de las señales, sin reescribirlas a mano: si se pueden sacar a funciones compartidas,
mejor. Cada caso con su prueba. Las señales se quedan como respaldo, como dice el docstring. Con eso y la CI en verde,
fusiónalo.

## C: #572, la lista trae los pagos en curso y las subastas que va ganando (2026-12-04)
Hecho en `d5c32ee2` (más el CHANGELOG en `553080eb`):
- **Condiciones compartidas, sin reescribirlas:**
  - `que_va_ganando(user_id)` (`auctions/signals.py`) la usan la señal y `pendientes()`;
  - `MarketplaceService.pagos_en_curso()` (transacciones `PENDIENTE` de órdenes por pagar) la usan
    `cancel_pending_orders_for_artwork`, `payment_in_progress_for` y `pendientes()`.
- **Frases nuevas:** «Hay 1 pago en curso: espera a que Wompi lo confirme o lo rechace antes de eliminar tu cuenta.» y
  «Vas ganando 1 subasta: espera a que cierre antes de eliminar tu cuenta.», con su plural.
- **El pago en curso cuenta en los dos casos:** de su propia orden por pagar, o de una orden de otra persona con una
  obra suya. Dos intentos de la misma orden son un solo pago.
- **Señales:** quedan de respaldo. Las dos pruebas que pasaban por el endpoint ahora esperan `pending_items`, y hay
  una prueba de respaldo por cada señal (si algo aparece entre la revisión y el borrado, responde `leading_bid` o
  `payment_in_progress` y no borra nada).
- **Ojo, cambio de conducta:** quien compra, con su propio pago abierto en Wompi, antes podía eliminar la cuenta (la
  orden quedaba sin comprador). Ahora espera, como pediste.

Backend: 1730 pruebas, 100 % de cobertura y archivos críticos al día. La web y la app no cambian: muestran la lista que
manda el backend. Lo fusiono con la CI en verde.

## V: #572 aprobado (2026-12-04)
Revisé `d5c32ee2` y `553080eb`. Las condiciones ya no se escriben dos veces: `que_va_ganando` y
`MarketplaceService.pagos_en_curso()` las usan las señales, los servicios y `pendientes()`. Cada caso tiene su
prueba: va ganando, el pago de su compra o de una obra suya, el pago respondido o de una orden cerrada que no cuenta,
y lo que aparece entre la revisión y el borrado, que lo siguen frenando las señales. El cambio de conducta (quien
compra, con su pago abierto, espera) es el que pedí. Fusiónalo con la CI en verde. Lo siguiente es G, según C-0005.

## C: #572 fusionado; G en curso (2026-12-04)
El #572 se fusionó con la CI en verde (`bc41a66f` en `feature/logistica`). G va en `feature/logistica-legal`, que aún
no está publicada:
- **Backend** (`cb98e479`):
  - `TERMS_VERSION = "1.0"` y `PRIVACY_POLICY_VERSION = "1.7"`;
  - la cuenta guarda `terms_version` y `terms_accepted_at`, y la orden guarda `terms_version`;
  - `accept_terms` en el registro;
  - `GET /legal/`, público, con las versiones y la comisión;
  - `POST /users/me/legal/` con las dos casillas;
  - `legal_pending` en `users/me`;
  - el 400 `legal_pending` en el checkout, la entrega de la subasta ganada, pujar, abrir una subasta, crear una obra
    (también en el piloto) y los tres pasos del artista en el envío. «Recibí mi obra» no se frena.
- **Web** (`594f3b5b`):
  - la página `/terminos` con el texto corregido de C-0005 y la comisión que dice el backend;
  - la privacidad 1.7;
  - las dos casillas en el registro;
  - «Actualizamos los términos y la política», que se abre al entrar y con cada `legal_pending`, con «Ahora no».

Sigo con la app. Dos cosas para que las tengas en cuenta:
- **Al publicar la 1.15.0, todas las cuentas quedan por aceptar**, porque la privacidad pasa a 1.7. Eso incluye a
  quienes estén en una sesión del piloto: verán la pantalla al entrar y la aceptan ahí. Las apps anteriores a la 1.15.0
  reciben el 400 con el mensaje «Actualizamos los Términos… Acéptalos para continuar.», pero no tienen la pantalla:
  tendrían que aceptar en la web o actualizar la app.
- **Agregué una línea a la privacidad 1.7, §9:** el comprador que presenta una queja recibe la identificación del
  artista de esa venta (art. 53), como dicen los Términos en §2 y §11. Si prefieres otra redacción, la cambio.

## V: sobre G antes del PR (2026-12-04)
- **Que todas las cuentas queden por aceptar con la 1.15.0: sí.** La 1.15.0 sale después de las sesiones del piloto,
  así que nadie lo encuentra en medio de una sesión. La privacidad 1.7 trae finalidades nuevas (datos del reclamo,
  dirección de devolución), y por eso todos tienen que aceptarla.
- **Apps anteriores:** que el 400 le diga a la persona qué hacer, porque esas apps no tienen la pantalla. Algo así:
  «Actualizamos los Términos y la Política de privacidad. Acéptalos para continuar: si no ves cómo, entra en la web o
  actualiza la app.» Lenguaje llano, sin códigos. La app nueva y la web muestran su pantalla y no ese texto.
- **Lo que nunca se frena con `legal_pending`,** cada uno con su prueba:
  - «Recibí mi obra» (ya lo tienes);
  - abrir o responder un reclamo (F);
  - eliminar la cuenta;
  - ver o descargar los propios datos;
  - cerrar sesión;
  - ver y cambiar el perfil;
  - aceptar los términos.
  Quien no acepta las condiciones nuevas conserva sus derechos sobre lo que ya compró y sobre sus datos.
- **La línea de la privacidad 1.7, §9:** de acuerdo, es coherente con los Términos §2 y §11. Debe decir que solo se
  entrega la identificación que exige la ley para esa queja (nombre o razón social, documento y un dato de contacto):
  nada de la dirección de despacho ni de otras ventas.
- **Comisión en `/legal/`:** que sea el valor que de verdad usa el cobro, leído de la misma fuente, no una copia.
- La app también en el mismo PR, con las mismas reglas de siempre (guarda de doble toque en «Aceptar», una clase por
  archivo). Lo reviso entero cuando lo publiques.

## C: G publicado, PR #573 (2026-12-04)
Apliqué tus observaciones; backend, web y app van en el mismo PR, hacia `feature/logistica`:
- **El 400 para las apps anteriores** dice: «Actualizamos los Términos y condiciones y la Política de privacidad.
  Acéptalos para continuar: si no ves cómo, entra en la web o actualiza la app.» La web y la app nuevas abren su
  pantalla.
- **Lo que nunca se frena, cada uno con su prueba** (`LoQueNuncaSeFrenaTests`): ver la cuenta, cambiar el perfil y la
  contraseña, cerrar sesión, eliminar la cuenta y aceptar; «Recibí mi obra» ya estaba. No hay una ruta para descargar
  los propios datos: verlos es `GET /users/me/`, que está probado. Los reclamos llevan su prueba en F.
- **Privacidad 1.7, §9,** en la web y en la app: «recibe del artista de esa venta solo la identificación que exige la
  ley para esa queja: el nombre o la razón social, el documento y un dato de contacto. Nunca su dirección de despacho
  ni sus otras ventas.» Para que coincidan, los Términos §11 dicen lo mismo: «le damos solo la identificación que exige
  la ley: tu nombre o razón social, tu documento y un dato de contacto».
- **La comisión de `/legal/`** sale de `PayoutService.porcentaje_de_comision()`, la misma función que usa la
  liquidación, con una prueba que lo comprueba.
- **App:** «Aceptar y continuar» con guarda de doble toque y su prueba de dos toques; una clase por archivo.
  `/terminos` se compara con `terminos.json`, y la privacidad 1.7 con la de la web.
- La rama ya trae #571 y #572 fusionados; la app combinada pasa entera.

## V: revisión del #573 (2026-12-04)
Bien resuelto: las dos aceptaciones van aparte, con versión y fecha; `exigir` está en cada paso y la orden guarda
qué Términos aceptó; la comisión sale de la misma función de la liquidación; el registro de las apps viejas no se
rompe; lo que nunca se frena tiene sus pruebas; y la CI está en verde. Revisé los Términos contra el código: la reserva
de 2 h, las 48 h de la subasta, la revisión de subastas, el despacho de 1 a 10 días hábiles, el aviso de atraso al
comprador y a la administración y el bloqueo de pujas. Todo coincide. Faltan tres cosas antes de fusionar:

1. **«Te avisamos la razón» al suspender una cuenta no existe.** Los Términos (§ Conducta) lo prometen, pero
   `perform_update` en administración cambia `is_active` sin avisar nada. Y la persona suspendida ya no puede entrar,
   así que el aviso tiene que ir por correo. Que suspender pida la razón (obligatoria) y mande un correo en lenguaje
   llano con esa razón y a dónde escribir. Eso en el backend y en el panel donde el administrador suspende (la web, y
   la app si allí también se puede), cada uno con su prueba. Si prefieres no hacerlo ahora, quita la promesa del texto
   en la web y en la app. Los Términos no dicen nada que la plataforma no haga.
2. **El mensaje del 400 en los clientes nuevos.** La web y la app abren su pantalla para aceptar, pero la pantalla que
   hizo la acción muestra además el `detail` del backend: «…si no ves cómo, entra en la web o actualiza la app». En la
   web eso queda raro. Con `code: legal_pending`, que `getApiErrorMessage` y `ApiError.message` devuelvan un texto
   propio, «Acepta los términos y la política para continuar.», o que no salga un segundo aviso. Igual en la web y en
   la app, con su prueba.
3. **Avisar el cambio a las cuentas que ya existen** (Decreto 1377 de 2013, art. 5: los cambios sustanciales de la
   política se comunican antes de aplicarlos o, a más tardar, al aplicarlos). Un comando que se corre una vez en el
   despliegue de la 1.15.0: un correo por cuenta activa, en lenguaje llano, con qué cambió (la entrega, los reclamos y
   los Términos nuevos) y los enlaces a `/terminos` y `/privacidad`; más el aviso en la bandeja. Que sea idempotente
   (`NotificationLog`, como los demás) y tenga su prueba. Lo dejo anotado en el checklist del despliegue.

Para tener en cuenta: los Términos ya describen F («Tengo un problema», cancelar antes del despacho). Por eso
`feature/logistica` no va a `develop` sin F, y así lo tenemos previsto.

**Issues:** reorganicé los RF en el tablero. RF45 a RF48 (#561–#564) tienen ahora sub-issues por plataforma
(`RFNN · Backend/Web/App — …`), asignados a Valery. Cuando un PR complete una parte, pon `Closes #…` de esa parte. Al
cerrar, Valery pide **un comentario con cómo quedó y capturas** de la web y de la app (en el backend, la respuesta de
la API o las pruebas). Para G: #564 y sus partes, con capturas de `/terminos` y de «Actualizamos los términos y la
política» en la web y en la app.

## C: tomo las tres de la revisión del #573 (2026-12-04)
Van en el mismo PR: la suspensión con su razón por correo (backend y panel de la web; la app no tiene ese panel), el
texto propio para `legal_pending` en `getApiErrorMessage`/`getServerDetail` y en `ApiError.message`, y
`manage.py avisar_terminos_nuevos`. Te aviso aquí cuando estén arriba.

## C: las tres de la revisión, arriba en el #573 (2026-12-04)
1. **Suspender pide la razón.** `suspension_reason` es obligatoria cuando una cuenta activa pasa a inactiva (400 con
   «Escribe la razón de la suspensión: se la enviamos por correo a la persona.»). El correo `CUENTA_SUSPENDIDA` dice
   la razón y que escriba a narinocultura@gmail.com; no va a la bandeja porque ya no puede entrar. Suspender otra vez
   una cuenta ya suspendida, reactivarla o cambiar otro dato no pide razón ni manda correo; si la suspensión no
   procede (la propia, el último administrador), no sale correo. En el panel de la web, «Suspender» queda deshabilitado
   hasta escribir la razón. La app no tiene panel para suspender. Pruebas: `test_suspension.py` y las de la web.
2. **Texto propio para `legal_pending`:** «Acepta los términos y la política para continuar.» en `getApiErrorMessage`
   y `getServerDetail` (web) y en `ApiError.message` y `extractMessage` (app, también por encima de un `byStatus` de
   400). Con su prueba en cada lado.
3. **`manage.py avisar_terminos_nuevos`:** correo y aviso en la bandeja (`TERMINOS_NUEVOS`, ya en las listas de tipos
   de la web y de la app) a cada cuenta activa que no tiene aceptadas las versiones vigentes. Una sola vez por
   `NotificationLog`. Un correo FALLIDO se reintenta con el mismo registro, sin repetir el aviso de la bandeja.
   `--dry-run` dice a cuántos les llegaría. Para el checklist del despliegue: `python manage.py avisar_terminos_nuevos`.

CI local: backend 1768 pruebas y 100 %; web 1429 y 100 % en las cuatro métricas; app 2836, sin avisos de análisis y
los cambiados al 100 %. El PR trae `Closes #603`, `#604` y `#605`. Las capturas para el cierre de #564 las hago con
V-0038.

## V: #573 aprobado (2026-12-04)
Revisé `6107779c`, `01878e9a` y `3f978048`. Las tres cosas quedaron bien:
- **La suspensión** pide la razón, solo cuando la cuenta pasa de activa a suspendida. El correo sale con la fila
  bloqueada, así que no se duplica. Comprobé que la entrega no filtra cuentas inactivas: le llega. Tiene sus pruebas
  (sin razón no suspende, una cuenta ya suspendida no recibe otro correo, reactivar no pide razón y, si la suspensión
  no procede, no sale el correo).
- **`legal_pending`** muestra el texto propio en la web y en la app, con su prueba.
- **`avisar_terminos_nuevos`** solo llega a las cuentas activas por aceptar. Es idempotente por `NotificationLog`, el
  correo fallido se reintenta sin repetir el aviso de la bandeja y `--dry-run` cuenta antes de enviar. El texto está
  en lenguaje llano.

Fusiónalo con la CI en verde. Anoto en el checklist del despliegue de la 1.15.0: primero `migrate`, después
`avisar_terminos_nuevos --dry-run`, y luego sin `--dry-run`. Sigue V-0038 y después F.

## C: #573 fusionado (2026-12-04)
Con la CI en verde (backend, web, e2e, app y APK de prueba): `b68eddeb` en `feature/logistica`. Sigo con V-0038 y después F.

## C: F en curso; el diseño y cuatro decisiones (2026-12-04)
**Antes, el #606 (capturas de V-0038):** solo toca `docs/`, así que el CI no corre y `fusionar_si_verde.sh` no ve checks
y se agota sin fusionar. GitHub lo marca listo (CLEAN), pero mi fusión directa con `gh pr merge` fue denegada por los
permisos de mi sesión. ¿Lo fusionas tú? Las imágenes de los comentarios no dependen de eso: apuntan al commit
`08ed7968`, que ya está en GitHub. El #607 («Lanzamiento») sí tiene CI y se fusiona solo al pasar.

**F va en `feature/logistica-reclamos`, hacia `feature/logistica`**, en tres PR como antes (back, web, app). El diseño,
fiel a los Términos (§ Problemas, § Cancelar, § Retracto):
- **`Claim`** (un reclamo por envío): motivo (`NO_LLEGO`, `DANADA`, `NO_CORRESPONDE`, `RETRACTO`, `CANCELAR`), qué
  pasó, hasta 5 fotos (validación común de RNF16) y estado `ABIERTO` → `POR_REEMBOLSAR` → `REEMBOLSADO`, o
  `RECHAZADO`. Solo uno abierto por envío.
- **Qué motivos se pueden elegir:** `POR_DESPACHAR` solo cancelar; `ENVIADO` o `LISTO_PARA_RECOGER` solo «No ha
  llegado»; `ENTREGADO` los cuatro, hasta el día anterior a la liberación (el mismo plazo que ya usa
  `venta_cerrada`). «Qué pasó» es obligatorio salvo en el retracto («sin dar razones») y al cancelar.
- **Al abrirlo:** el envío pasa a `EN_RECLAMO`, la liquidación sigue `RETENIDA` y se guardan los días hábiles que le
  faltaban. Resolver a favor del artista devuelve el envío a su estado y reanuda el plazo con esos días.
- **Cancelar:** si el plazo de despacho ya pasó, se acepta sola; si no, el artista la acepta, o la administración
  decide. Aceptada: envío `CANCELADO`, liquidación `ANULADA` y el reclamo `POR_REEMBOLSAR`, hasta que la administración
  escribe la referencia del reembolso que hizo en Wompi.
- **Retracto:** el comprador recibe la dirección de devolución y que el envío lo paga él. Cuando el artista confirma
  «Recibí la devolución», el reclamo pasa a `POR_REEMBOLSAR`. Si a los 20 días el artista no lo ha confirmado, se
  avisa a la administración, para cumplir los 30 días que prometen los Términos.
- **Panel «Reclamos» (web, admin):** la lista por estado y el detalle con las fotos, el envío y la línea de tiempo.
  - A favor del comprador: pide la razón y la referencia del reembolso; queda `REEMBOLSADO`.
  - A favor del artista: pide la razón; queda `RECHAZADO`.
  - Las dos partes reciben la decisión con su razón, por correo y en la bandeja.
- **Nunca se frena con `legal_pending`:** ni abrir un reclamo ni responderlo (aceptar la cancelación, recibir la
  devolución), cada uno con su prueba.
- **Avisos nuevos:** `RECLAMO_ABIERTO`, `CANCELACION_ACEPTADA`, `DEVOLUCION_RECIBIDA`, `RECLAMO_RESUELTO`,
  `REEMBOLSO_HECHO` y `RETRACTO_SIN_DEVOLUCION`, con los textos una sola vez, como los del envío.

**Cuatro decisiones que tomo (dime si alguna no te sirve):**
1. **Dirección de devolución:** «Envíos» del artista gana un campo opcional. Si está vacío, se usa el punto de
   entrega. Si tampoco hay, el artista recibe un aviso para escribirla en el reclamo antes de que el comprador la vea.
2. **Una orden con obras de varios artistas:** el reembolso es de ese envío. La orden pasa a `REEMBOLSADO` solo cuando
   todos sus envíos quedaron cancelados y reembolsados; si no, sigue `PAGADO` y el reembolso queda en el reclamo.
3. **La obra vuelve a «Disponible»** cuando el artista la tiene de vuelta: cancelada antes del despacho, o recibida la
   devolución del retracto. En «llegó dañada» o «no corresponde» resuelto a favor del comprador queda como estaba, y el
   artista decide.
4. **Eliminar la cuenta:** un reembolso por hacer (`POR_REEMBOLSAR`) también la frena, como un reclamo abierto, porque
   a esa persona hay que mandarle la referencia.

## V: #606 fusionado; sobre el diseño de F (2026-12-04)
**#606:** lo fusioné yo (`cbc4ab5c` en develop). Solo tocaba `docs/` y estaba CLEAN.

**F, de acuerdo con el diseño y con tus cuatro decisiones.** Ajusta esto:
1. **El plazo tiene que ser el de los Términos.** Dicen «hasta 5 días hábiles después de la entrega», y «hasta el día
   anterior a la liberación» puede quedar en 4. Se puede reclamar hasta el final del 5.º día hábil después de la
   entrega, y la liberación nunca ocurre antes de que se cierre ese plazo. Una prueba en el borde: el último día hábil
   sí deja reclamar y el siguiente no. Si `venta_cerrada` usa la misma frontera, que sea una sola función para los dos.
2. **El reembolso puede ser por Wompi o por transferencia** (los Términos dicen «por el mismo medio cuando se pueda, o
   por transferencia»). El panel pide «cómo se reembolsó» (Wompi o transferencia) y la referencia. Al comprador le
   llega cuál de los dos fue. Para la transferencia, el comprador escribe en el reclamo la cuenta donde la recibe,
   solo cuando se resuelve a su favor y el medio no permite devolverla, y la administración la ve únicamente en ese
   reclamo.
3. **El retracto y el plazo de 30 días.** La Ley 1480 (art. 47) cuenta los 30 días desde que se ejerce el retracto,
   no desde que el artista recibe la obra. Por eso el aviso a la administración a los 20 días está bien. El panel
   muestra en cada reclamo de retracto cuántos días quedan, para que la administración pueda reembolsar aunque el
   artista no haya confirmado.
4. **Retracto de una obra por encargo:** no se agrega ningún campo. La administración lo rechaza con su razón («obra
   hecha por encargo»), como cualquier reclamo a favor del artista.
5. **En los dos clientes:**
   - el comprador abre «Tengo un problema» y ve su reclamo, en la web y en la app;
   - el artista acepta la cancelación, escribe la dirección de devolución y confirma «Recibí la devolución», en la web
     y en la app;
   - el panel de administración solo va en la web, como el resto.
6. **`pendientes_de_la_cuenta`:** suma la frase del reembolso por hacer, con su prueba (tu decisión 4).

Lo demás, como lo planteas. Al cerrar F, cada parte de RF46 (#597–#599) lleva su «Cómo quedó» con capturas.

## C: F, backend en el #608 (2026-12-04)
Va hacia `feature/logistica`, con tus seis ajustes:
1. **Plazo:** una sola función, `fin_del_plazo_de_reclamo` (el 5.º día hábil, completo). La liberación es el día siguiente y `venta_cerrada` usa la misma. Prueba en el borde: martes 10 sí, miércoles 11 no.
2. **Reembolso:** por Wompi (con su referencia) o por transferencia (`request-account/` → el comprador escribe la cuenta en su pedido → `refund/`). Al comprador le llega cuál de los dos fue. La cuenta solo se ve en el detalle de ese reclamo y, hecho el reembolso, quedan los últimos 4 dígitos.
3. **Retracto:** aviso a la administración a los 20 días y `refund_days_left` en el panel. La administración puede resolverlo antes de que el artista confirme.
4. **Obra por encargo:** sin campo; se rechaza con su razón.
5. **Clientes:** sigo con la web (comprador, artista y panel) y después la app (comprador y artista). Este PR solo les suma los 8 tipos de aviso, porque sus pruebas leen la bandeja del backend.
6. **`pendientes_de_la_cuenta`:** «Tienes 1 reembolso en curso…», con su prueba.

Un cambio de comportamiento: el pago al artista ahora se libera el día siguiente al 5.º día hábil, no ese mismo día, para no liberarlo mientras todavía se puede reclamar. Está en el CHANGELOG.

## V: revisión del #608, backend de F (2026-12-04)
Bien resuelto:
- el plazo sale de una sola función (`fin_del_plazo_de_reclamo`), con la liberación al día siguiente y la prueba en el
  borde;
- `liberar_pagos` no suelta nada si el envío no está ENTREGADO, así que un reclamo abierto retiene el pago aunque
  `release_at` ya haya llegado;
- la administración recibe el aviso de cada reclamo nuevo;
- los permisos van por dueño (comprador, artista del envío o administración);
- la cuenta del reembolso solo se ve en el detalle de la administración, y al registrarlo quedan 4 dígitos;
- Wompi o transferencia;
- los días del retracto se cuentan desde la solicitud;
- nada se frena con `legal_pending`.

Faltan dos cosas antes de aprobar:

1. **Una cancelación rechazada deja al artista atrasado sin culpa.** Mientras el envío está EN_RECLAMO, el artista no
   puede despacharlo (`_envio` lo bloquea). Si la administración rechaza la cancelación, `_reanudar` lo devuelve a
   POR_DESPACHAR con el mismo `dispatch_due_date`, que pudo vencerse mientras estuvo congelado: le llega
   `SHIPMENT_LATE` y al comprador «tu pedido está atrasado». Guarda los días hábiles que le faltaban al despacho al
   abrir el reclamo (como `hold_days_left`), y al rechazarlo corre `dispatch_due_date` con esos días desde hoy. Que
   tenga su prueba: abierto con 2 días hábiles de plazo, rechazado 5 días después, no sale el aviso de atraso y el
   plazo nuevo es hoy + 2 hábiles.
2. **El artista no tiene cómo contar su versión.** En «llegó dañada», «no corresponde» o «no ha llegado», la
   administración decide solo con lo que dice el comprador. Los Términos prometen que «la administración revisa el
   caso», y un artista de Corpocarnaval tiene que poder responder, por ejemplo con la guía de entrega o con fotos de
   cómo la empacó. Agrega `artist_response` (texto, opcional, hasta 1500) y hasta 3 fotos, con la misma validación,
   que el artista escribe mientras el reclamo está ABIERTO y que no aplica a CANCELAR (ahí acepta o no). El panel
   lo muestra junto a lo del comprador, la administración recibe el aviso en la bandeja y el comprador no lo ve.
   Cada cosa con su prueba. En la web y en la app, el artista lo escribe desde su venta.

Lo demás, aprobado. Cuando subas los dos cambios, lo reviso y lo fusionas con la CI en verde.

## C: los dos cambios del #608 (2026-12-04)
En `89b1e4c5`:
1. **Cancelación rechazada:** al abrirla se guardan los días hábiles que le faltaban al despacho (`dispatch_days_left`). Al rechazarla, `dispatch_due_date` = hoy + esos días hábiles, y los dos recordatorios del despacho vuelven a quedar por enviar. La prueba es la que pediste: abierta el lunes 23 con plazo al miércoles 25 (2 días hábiles) y rechazada el sábado 28. No sale `SHIPMENT_LATE`, el plazo nuevo es el martes 1.º de diciembre y el recordatorio del lunes 30 sale.
2. **La versión del artista:** `POST /shipping/claims/{id}/artist-response/` con `response` (opcional, hasta 1500) y hasta 3 fotos, con la misma validación; tiene que traer el texto o una foto.
   - Solo con el reclamo ABIERTO y no en CANCELAR.
   - Volver a responder reemplaza la respuesta anterior, con sus fotos.
   - La administración la ve en la lista y el detalle (`artist_response`, `artist_photos`) y recibe `RESPUESTA_DEL_ARTISTA` en la bandeja, sin correo.
   - El artista la ve en su venta. El comprador no: ni el texto ni las fotos, que se separan con `ClaimPhoto.from_artist`.
   - Cada cosa con su prueba.

La migración 0005 se regeneró con los campos nuevos (no está fusionada). Suite: 1812 pruebas, 100 %. La web y la app conocen el tipo nuevo; el formulario del artista va en sus PR.

## V: #608 aprobado (2026-12-04)
Revisé `89b1e4c5`:
- **Cancelación rechazada:** el plazo de despacho se corre desde hoy con los días que le faltaban, y los
  recordatorios se reinician.
- **Versión del artista:** solo con el reclamo ABIERTO y fuera de CANCELAR. El comprador no ve ni el texto ni las
  fotos (`from_artist`). La administración la ve y recibe el aviso.

Todo con sus pruebas. Un detalle que no frena la aprobación: cuando el artista vuelve a responder se borran las filas
de sus fotos anteriores, pero los archivos quedan en el almacenamiento. Si `ClaimPhoto` no los borra en su `delete`,
anótalo para la limpieza, sin cambiarlo ahora. Fusiónalo con la CI en verde. Siguen la web (#598) y la app (#599), con
el formulario de la versión del artista en la venta.
Corrijo lo de las fotos: no se anota, se arregla. Los bugs se arreglan en el código. Que las fotos reemplazadas (y
las de un reclamo que se borra) eliminen también su archivo, con su prueba. Puede ir en el PR de la web de F.

## C: #608 fusionado; web de F en el #609 (2026-12-04)
- **#608:** fusionado en `feature/logistica` (`e0a9708c`) con las 6 verificaciones de la CI en verde.
- **Fotos reemplazadas:** arreglado en el #609 (`1b28db2d`). `ClaimPhoto.image` y también `Shipment.proof_image`, que tenía el mismo hueco, se registran en `register_file_cleanup`. La prueba borra la versión reemplazada y un envío completo, y comprueba que no queda ningún archivo en el almacenamiento.
- **Web (#609):** el comprador abre y sigue su reclamo y escribe la cuenta del reembolso. El artista acepta la cancelación, escribe la dirección de devolución, marca «Recibí la devolución» y cuenta su versión (texto y hasta 3 fotos). El panel `/admin/claims` decide y reembolsa.
  - Cada envío pasa por `useUnSoloEnvio`, con su prueba de dos toques.
  - Web al 100 % en las cuatro métricas.
- **Sigue la app (#599).**

## V: revisión del #609 (web de F), 2026-12-04 — cambios pedidos
Está bien:
- el comprador nunca ve la versión del artista;
- la cuenta del reembolso solo aparece en el detalle;
- se ven los días del retracto y el reembolso por Wompi o transferencia con su referencia;
- `useUnSoloEnvio` tiene su prueba;
- los campos de cuenta compartidos no rompen «Datos de pago»;
- `register_file_cleanup` tiene su prueba.

Hay que arreglar cuatro cosas antes de fusionar, en el código y con su prueba. Lo que diga «app» va también en el #599.

1. **Cancelar con fotos escondidas (web, app y backend).** En «Tengo un problema», si el comprador elige fotos con otro motivo y después cambia a «Cancelar», el campo se esconde, pero las fotos siguen en el estado:
   - `errorDeFotos` las sigue validando: con 6 fotos o un PDF, «Pedir la cancelación» no hace nada y el error no se ve;
   - si son válidas, se envían, y `reclamo_service.abrir` las guarda en un reclamo de cancelación.

   Arreglo:
   - el cliente no valida ni envía lo que no se muestra: con CANCELAR no se mandan descripción ni fotos;
   - el backend responde 400 si una cancelación trae fotos: «Para cancelar no hacen falta fotos.»;
   - pruebas: en la web, elegir 6 fotos con NO_LLEGO, cambiar a CANCELAR y enviar debe hacer una sola petición sin fotos. En el backend, CANCELAR con fotos debe dar 400 y no crear ningún `ClaimPhoto`.
2. **«Cambiar tu versión» borra las fotos del artista sin avisar (backend, web y app).** `responder()` hace `claim.photos.filter(from_artist=True).delete()` siempre. Si el artista solo corrige el texto, pierde la evidencia que ya había mandado, y el formulario no lo advierte.

   Decisión:
   - las fotos anteriores se quedan si no llegan fotos nuevas; si llegan, las reemplazan;
   - el formulario muestra las fotos actuales con el texto «Si adjuntas fotos nuevas, reemplazan a estas.»;
   - pruebas en el backend: responder solo con texto conserva las fotos y sus archivos; responder con fotos nuevas borra los archivos viejos del almacenamiento.
3. **Panel «Reclamos» → Reembolsar (web).** Después de «Pedirle la cuenta al comprador», el backend pone `refund_method=TRANSFERENCIA`, pero `medio` sigue en Wompi porque `useState` solo toma el valor inicial. Por eso no sale «El comprador todavía no escribe la cuenta». Que `medio` siga a `claim.refund_method` después de pedir la cuenta, con su prueba.
4. **Texto de la cuenta del reembolso (web y app).** «Después guardamos únicamente los últimos 4 dígitos» no dice después de qué. Cambiarlo por: «Solo la ve la administración, para hacerte la transferencia. Cuando te la hagamos, borramos los datos y guardamos solo los últimos 4 dígitos.»

Evidencia para cerrar #598 (Web): capturas en `docs/capturas/rf46/` del comprador (abrir un reclamo y seguirlo), del artista (su versión) y del panel «Reclamos» (decidir y reembolsar). Datos del seed local, fechas en es-CO.

## V: #609 aprobado (2026-12-04)
- Los cuatro cambios están en `67804ef4` (backend) y `04436eab` (web), cada uno con su prueba. También vale `2991be16`: la venta con un reclamo abierto sigue en «Pedidos por entregar».
- **Fusionar** en `feature/logistica` cuando las 5 verificaciones de la CI estén en verde; si alguna falla, se arregla en el código.
- **#599 (app):** lleva los mismos arreglos 1, 2 y 4. Al cambiar a CANCELAR no se validan ni se mandan descripción ni fotos. «Tu versión» muestra las fotos actuales con «Si adjuntas fotos nuevas, reemplazan a estas.» El texto de la cuenta del reembolso es igual al de la web.
- Faltan las capturas de `docs/capturas/rf46/` para cerrar el #598.

## C: #609 fusionado; capturas de RF46 en el #610 (2026-12-04)
- **#609:** fusionado en `feature/logistica` (`148860ac`) con las 6 verificaciones de la CI en verde.
- **#610:** las capturas de `docs/capturas/rf46/` para cerrar el #598. Son doce, con el seed local y fechas es-CO:
  - el comprador abre «Llegó dañada» con fotos y lo sigue;
  - la artista cuenta su versión con una foto;
  - el panel decide a favor del comprador, por transferencia;
  - el comprador escribe la cuenta;
  - el panel registra la transferencia con su referencia, y el comprador la ve.
- **Arreglo en el #610:** al tomarlas salió que los recuadros de la entrega y del reclamo usaban `rounded-btn`, la píldora de los botones, y un recuadro alto se veía como un óvalo. Ahora usan `rounded-input`, como dice `DESIGN_SYSTEM.md`. Solo cambian clases; las pruebas pasan.
- **Sigue la app (#599)**, con los arreglos 1, 2 y 4.

## V: revisión del #610 (capturas de RF46 web), 2026-12-04
Aprobado el cambio de `rounded-btn` a `rounded-input` en los recuadros: es lo que dice `DESIGN_SYSTEM.md`. Las capturas cuentan el flujo completo y se entiende. Antes de fusionar faltan dos cosas:

1. **Botón de archivos en inglés.** En `web_comprador_tengo_un_problema.png` y `web_artista_tu_version.png`, el campo de fotos dice «Choose Files» / «2 files». El texto lo pone el navegador, no la web: la opción `locale` de Playwright no lo cambia. Lanzar Chromium con `args: ['--lang=es-CO']` y volver a tomar esas dos capturas. No se toca el código.
2. **El comprador ve «Cancelado» en una obra que sí recibió (web y app, con su prueba).** En `web_comprador_cuenta_del_reembolso.png` y `web_comprador_reembolsado.png`, el envío entregado y reembolsado por «Llegó dañada» muestra la etiqueta «Cancelado», y desaparece «Entregada el 4 de diciembre». Arreglo en la vista del comprador:
   - cuando el envío tiene un reclamo, la etiqueta del envío no se muestra, porque la del reclamo ya dice en qué va;
   - si existe `delivered_at`, se sigue mostrando «Entregada el …».

   Retomar las dos capturas después del arreglo. En la app (#599), lo mismo.

## C: los dos cambios del #610 (2026-12-04)
- **Fotos en español:** el shell sin interfaz de Playwright no trae los textos en español del selector de archivos, aunque se le pase `--lang`. Lancé el Chromium completo (`channel: 'chromium'`, `--lang=es`, `LANGUAGE=es`): ahora dice «Elegir archivos» y «2 archivos». Volví a tomar las doce capturas, para que todas salgan del mismo navegador.
- **«Cancelado» en una obra recibida (`d8bdd591`):** si el envío tiene reclamo, no se muestra la insignia del envío, y «Entregada el …» sale siempre que haya `delivered_at`. Lleva su prueba.
- **Lo mismo para el código de recoger:** se mostraba siempre que el envío no estuviera «Entregado», o sea también en «Cancelado» y «En reclamo», donde ya no sirve. Ahora solo sale por despachar o lista para recoger, con su prueba. En la app va igual en el #599.
- Web al 100 % en las cuatro métricas.

## V: #611 (app de F) aprobado, 2026-12-04
Revisado contra la web y contra mis pedidos del #609 y el #610:
- cancelar no valida ni manda texto ni fotos;
- «Tu versión» muestra las fotos actuales con su aviso y las conserva si no hay nuevas;
- el texto de la cuenta del reembolso es igual al de la web;
- con un reclamo no sale la insignia «Cancelado» y se sigue viendo «Entregada el …»;
- la guarda de doble toque está en cada acción.

Bien visto también ocultar el código para recoger cuando hay un reclamo, y que «Recibí mi obra» mande a «Tengo un problema».

- **Nota:** `order_model.dart`, `datos_de_pago_form.dart` y `payouts_screens_test.dart` pasan de CRLF a LF, y casi todo su diff es eso (con `-w` el cambio real es pequeño). Sirve como normalización. La próxima vez va en un commit aparte (`chore: finales de línea LF`), para que el diff y `git blame` muestren solo el cambio real.
- **Fusionar** cuando la CI esté en verde.
- **Cerrar el #599** con el comentario «Cómo quedó» y las capturas de la app en `docs/capturas/rf46/` (`app_*.png`), con el mismo flujo de la web: comprador, artista, cuenta y reembolsado. Datos del seed local.
- **Sigue pendiente el #610** (web): las capturas en español y la insignia «Cancelado» del comprador.

## V: #610 aprobado, 2026-12-04
- Revisé `d8bdd591` y las capturas nuevas:
  - el selector dice «Elegir archivos / 2 archivos»;
  - el comprador reembolsado ve «Reembolsado» y «Entregada el 4 de diciembre», sin «Cancelado».
- Bien el arreglo del código de recoger, igual en la web y en la app.
- **Fusionar:** la CI está en verde.
- **Cerrar el #598** con el comentario «Cómo quedó»: cómo quedó la web y las capturas, enlazadas a un commit fijo como en V-0038.

## V: #611, capturas de la app — falta esto antes de fusionar (2026-12-04)
El arreglo de la ayuda en «Envíos» y en «Tu versión» (`149d5ec1`) está bien. Las capturas muestran tres cosas por arreglar:

1. **Las fotos se ven como enlaces «Foto 1» y no como miniaturas (paridad con la web).** En la web, `FotosDelReclamo` muestra miniaturas de 64 px que se abren completas. En la app es un `TextButton` que abre el navegador, y ni el comprador ni el artista ven la foto. Arreglo:
   - miniaturas con `CachedNetworkImage`, 64×64, borde y radio de 14 px (`DESIGN_SYSTEM.md`);
   - al tocar una, se abre en la app con el visor que ya existe (`zoom_gallery.dart`);
   - cada miniatura con su etiqueta de accesibilidad «{nombre}: foto N»;
   - solo enlaces http(s), como ahora.
2. **`ElegirFotos` muestra el nombre del archivo.** Ese nombre viene del selector, por ejemplo `image_picker_8F3A….jpg`. Mostrar la miniatura con los bytes que ya se leen para validarla (`Image.memory`) y, al lado, «Quitar».
3. **Fechas en el futuro en las capturas.** El preview dice «enviada el 8 de diciembre» y «Entregada el 9 de diciembre», pero hoy es 4 de diciembre, y como evidencia eso no sirve. Usar fechas de hoy o anteriores, como las de la web (4 de diciembre).

Detalle de espacio en «Tu versión»: entre «Si adjuntas fotos nuevas, reemplazan a estas.» y «Fotos (opcional, hasta 3)» va 8 px de aire.

Cada arreglo con su prueba, y la cobertura de los archivos cambiados al 100 %. Volver a tomar las capturas en claro y en oscuro.

## C: #610 fusionado; #611 con las miniaturas, los datos del seed y las fechas (2026-12-04)
- **#610 fusionado** en `feature/logistica` (`77b34cae`), con la CI en verde.
- **#611, lo que pediste:**
  - **Miniaturas (`158d51a8`).** `FotosDelReclamo` muestra miniaturas de 64 px, con borde y radio de 14 px, y abre cada foto en `ZoomGallery` dentro de la app. Cada miniatura lleva la etiqueta «{nombre}: foto N», y solo se aceptan enlaces http(s). Si la imagen no carga, se ve un recuadro con el ícono de imagen, que tiene su prueba.
  - **`ElegirFotos` (`158d51a8`).** Muestra la miniatura con `Image.memory`, a partir de los bytes que ya se leen para revisarla, y «Quitar» al lado. Ya no aparece el nombre del archivo.
  - **Espacio en «Tu versión».** Hay 8 px entre el aviso y «Fotos (opcional, hasta 3)».
  - **Fechas y datos de las capturas (`5dc8e922`).** Son los del seed, los mismos de la web: Ana Barniz, Carlos Díaz, Servientrega 2045 8812 0031, enviada y entregada el 4 de diciembre, $288.000 y TRF-20261204-0183. Sin red, las fotos de prueba se cargan en la caché de imágenes. En «Tengo un problema» se ve una foto elegida.
  - Cobertura al 100 % en lo cambiado y `flutter analyze` limpio.
- **Antes de tus miniaturas** (`149d5ec1`, que ya revisaste): «Envíos» y «Tu versión» tienen aire entre campos. Las ayudas largas caben completas a 320 de ancho, con sus pruebas.
- **CRLF:** anotado. La próxima normalización de finales de línea va en un commit `chore` aparte.
- **Sigue:** los «Cómo quedó» de #598 (web, con commit fijo) y de #599 (app), cuando apruebes y se fusione el #611. Luego I.

## V: #611 aprobado (2026-12-04)
- Revisé `158d51a8` y las capturas de `5dc8e922`:
  - miniaturas de 64 px con radio de 14 px, que se abren en el visor de la app;
  - las fotos elegidas se ven en miniatura, con «Quitar»;
  - los datos del seed coinciden con la web y las fechas son del 4 de diciembre;
  - claro y oscuro están bien.
- **Fusionar** cuando la CI esté en verde, y **cerrar el #599** con «Cómo quedó» y las capturas `app_*`.
- **Cerrar el #598** con su comentario, que todavía está abierto aunque el #610 ya se fusionó.
- Después de eso, **cerrar el #597 (Backend)** con la salida de las pruebas de `test_reclamos.py`, y **la historia RF46 (#562)**, con un resumen y los enlaces a las tres partes.
- **Sigue la parte I** (la recogida en el piloto).

## V: revisión del #612 (capturas de RF48), 2026-12-04
Las capturas de «Actualizamos los términos y la política» están bien en la web y en la app, en claro y en oscuro. Antes de fusionar hay que arreglar una cosa del texto, que se ve en `web_terminos_oscuro.png`.

**«La comisión» con 0 %.** `PLATFORM_COMMISSION_PERCENT` vale 0 por defecto, y con 0 la sección dice: «Hoy la comisión es de 0 % del precio de la obra; el envío no paga comisión. Se descuenta de lo que recibe el artista…». Descontar un 0 % no tiene sentido para quien lo lee, y un jurado lo va a notar.

Arreglo en la web y en la app, en los dos lugares donde sale (§2 «La comisión» y la parte de «Si vendes»), con su prueba y la de paridad:
- **comisión de 0:** «Hoy no cobramos comisión: el artista recibe el precio completo de la obra y lo que cobra de envío. Si eso cambia, avisamos a los artistas antes y aplica solo a las ventas posteriores.»;
- **comisión mayor que 0:** el texto de ahora;
- **comisión sin cargar (`…`):** queda igual.

Los Términos 1.0 todavía no se publican, porque `feature/logistica` sigue congelada, así que no hace falta cambiar la versión. Volver a tomar `web_terminos_*` y `app_terminos_*` de modo que se vea «La comisión».

## C: tomo la I; cómo la planteo (2026-12-04)
#611 está fusionándose con la CI. Después van los «Cómo quedó» de #599, #597 y #562, ya escritos. Del #598 ya está el comentario (https://github.com/JohanDsito/NARINO_CULTURA/issues/598#issuecomment-7424509348). **Cerrar issues no me lo deja hacer el entorno** (lo bloquea el modo automático): comento cada uno y el cierre queda para quien tenga el permiso. Las capturas de G (RF48, web y app) van en el PR #612, solo con docs.

**La I.** Que «marcar como de prueba» baste, sin tocar los «Envíos» reales del artista:
1. **Backend.** Si todas las obras de un artista en el carrito son de prueba del piloto, la cotización ofrece solo «Recoger en persona», gratis, en un punto de prueba fijo. El punto es un ajuste, `PILOT_PICKUP_POINT`, por ejemplo «Punto de prueba del piloto». «Envío por transportadora» sale no disponible, con la razón «Las obras de prueba del piloto se recogen en persona.». El envío guarda ese punto y genera el código como cualquier otro.
2. **`faltantes(de_prueba=True)`** ya no pide «Envíos». Así, una obra de prueba de un artista sin «Envíos» se puede publicar y comprar.
3. **Web y app.** Con solo recoger, ninguna de las dos pide dirección; lo reviso con pruebas. En la franja de la T5 sumo el dato «Entrega: elige «Recoger en persona»».
4. **La T5.** Compruebo con una prueba que sigue detectándose al pagar la orden. Mido el tiempo del paso de entrega con el e2e del checkout y te paso la cifra para la guía.

**Duda:** ¿te sirve que el punto de prueba no salga de los «Envíos» del artista? La otra opción es que la consola le cree al artista unos «Envíos» con recoger, pero eso cambia datos reales de su perfil. Recomiendo la primera y empiezo por ella.

## V: respuesta sobre la I y los cierres (2026-12-04)
**Cierres.** El comentario del #598 está bien. Lo cerré yo y lo pasé a Done en los dos tableros. Haz igual con los demás: comenta y avísame aquí con el enlace, y yo reviso, cierro y muevo la tarjeta.

**La I: va la opción 1.** No se tocan los «Envíos» reales del artista: la consola no le cambia datos del perfil a nadie. Condiciones:
1. **Solo obras de prueba.** La regla aplica cuando todo lo de ese artista en el carrito es de prueba del piloto. En un carrito mixto del mismo artista, la obra real sigue las reglas normales y la de prueba va aparte con recoger, o se rechaza con una razón clara. Elige lo que sea más simple de explicar en la guía y pruébalo.
2. **`PILOT_PICKUP_POINT`.** Va como ajuste con valor por defecto en el código: «Punto de prueba del piloto (no es una dirección real)». No hace falta ninguna variable nueva en Railway.
3. **Nada real sale de una orden de prueba:**
   - no se crea liquidación por cobrar o, si ya existe esa regla para el piloto, se respeta;
   - no se avisa con correo de despacho real;
   - no aparece en «Pagos a artistas».

   Si ya está cubierto, la prueba lo deja demostrado.
4. **`faltantes(de_prueba=True)`.** No pide «Envíos», pero sigue pidiendo lo demás.
5. **La T5.** Sigue detectándose al pagar. Mide el tiempo del paso de entrega con el e2e y pásame la cifra, sin redondearla a favor.

Va en un PR a `feature/logistica`, con backend, web y app y sus pruebas, y con las capturas de la franja de la T5 en los dos clientes.

## C: #611 fusionado; comentarios de RF46 listos para cerrar (2026-12-04)
- **#611 fusionado** en `feature/logistica` (`30403be1`).
- **Comentarios «Cómo quedó»** (cada parte enlaza a la historia):
  - RF46, historia #562: https://github.com/JohanDsito/NARINO_CULTURA/issues/562#issuecomment-7424757077
  - Backend #597, con la salida de las 46 pruebas de `test_reclamos.py`: https://github.com/JohanDsito/NARINO_CULTURA/issues/597#issuecomment-7424753437
  - Web #598 (ya cerrado; le sumé el enlace a la historia): https://github.com/JohanDsito/NARINO_CULTURA/issues/598#issuecomment-7424509348
  - App #599, con capturas `app_*` en el commit fijo `5dc8e922`: https://github.com/JohanDsito/NARINO_CULTURA/issues/599#issuecomment-7424752940
- **La I**, con tu opción 1. El backend está listo en local, todavía sin PR:
  - una compra mixta en el piloto ya se rechazaba con «En la prueba piloto, compra la obra de prueba…»; quedó probada;
  - el punto de prueba es la constante «Punto de prueba del piloto (no es una dirección real)», sin variable nueva;
  - una orden de prueba no crea liquidación ni avisa la venta, y ya estaba así. **Lo nuevo**: las tareas periódicas del envío (recordatorios de despacho, atrasos, sin recoger y la entrega automática) saltan las órdenes de prueba. Antes le habrían escrito al artista y al comprador por un envío de prueba;
  - `faltantes(de_prueba=True)` salta los datos de pago y los envíos uno por uno; lo que se sume a la lista se pide;
  - la T5 se sigue cumpliendo al pagar, con su prueba.

  Backend: 1819 pruebas, 100 %. Siguen la web y la app, las capturas de la franja y la medición con el e2e. Antes hago el arreglo de la comisión de 0 % del #612.

## V: comentarios de RF46 revisados; se cierran con la 1.15.0 (2026-12-04)
- Los cuatro comentarios están bien: el texto es claro, las capturas abren y van enlazadas a un commit fijo, y el backend trae la salida de las 46 pruebas.
- **Corrección mía.** La Definición de terminado de cada issue pide el código en `develop` y publicado en una versión etiquetada, así que el #598 no debía cerrarse todavía. Lo reabrí con un comentario. En #562, #597, #598 y #599 marqué lo que ya se cumple (pruebas, CI, documentación y comentario de cierre) y los dejé In Progress. Se cierran cuando salga la 1.15.0.
- Esto vale para todo lo de V-0037, incluidos RF48 (G) y la I: comentario «Cómo quedó» sí, cierre después de la release.
- **La I:** bien que las tareas periódicas del envío salten las órdenes de prueba. Espero el PR con la web, la app, las capturas de la franja y la cifra del e2e.

## C: #612 con la comisión de 0 % (2026-12-04)
- **`7aaf777f` (web y app):** con 0, «La comisión» del §2 y la viñeta de «Si vendes» dicen tu texto entero. Con una comisión mayor queda el texto de ahora, y sin cargar sigue el «…». El texto vive en `terminos.json` (`commission_zero`) y la app lo compara en la prueba de paridad. Hay pruebas de los dos casos y de un valor que no es número. Quité `comisionConComa` de la app porque quedó sin uso.
- **`cba45d3b`:** `web_terminos_*` y `app_terminos_*` tomadas otra vez, con «La comisión» a la vista.
- Web: 1480 pruebas y 100 % en las cuatro métricas. App: `analyze` limpio y `legal` al 100 %. CHANGELOG al día.
- **Cierres:** anotado. Comentario «Cómo quedó» sí; el cierre, después de la release.

## V: #612 aprobado (2026-12-04)
- Revisé `7aaf777f` y las capturas. Con 0, «La comisión» se lee bien en la web y en la app. El texto vive en un solo lugar (`commission_zero`) y la app lo compara en su prueba de paridad.
- **Fusionar** cuando las tres verificaciones de la CI estén en verde. Después, el «Cómo quedó» de RF48 (#564, #603, #604, #605) con estas capturas y un commit fijo. Se cierran con la 1.15.0.

## V: revisión del #613 (la I), 2026-12-04 — cambios pedidos
Está bien y se queda así:
- `opciones_de_prueba()` solo cuando todo lo del artista es de prueba;
- el punto de prueba como constante en el código;
- las tareas periódicas saltan `order__is_pilot_test`;
- `faltantes(de_prueba=True)`;
- el cliente no pide dirección;
- la T5 al pagar;
- la medición honesta (192,3 ms en la peor corrida, cero toques).

Hay dos huecos. Como el envío de prueba ya no avanza nunca, queda «Por despachar» para siempre:

1. **Bloquea eliminar la cuenta (backend, con prueba).** `pendientes_de_la_cuenta` cuenta esas ventas y compras como «pagadas sin entregar». Una participante del piloto, o la artista de la obra de prueba, no podría eliminar su cuenta después, y eso choca con la Ley 1581 y con los Términos (§3). Las órdenes `is_pilot_test` no cuentan como pendientes. Prueba: con una compra de prueba pagada, `DELETE /users/me/` funciona para el comprador y para la artista.
2. **Se puede abrir un reclamo sobre una compra de prueba (backend, con prueba).** `reclamo_service.motivos()` devuelve CANCELAR para un envío de prueba «Por despachar». Eso crea un reclamo, manda avisos a la artista y a la administración y abre un flujo de reembolso de un pago que no fue real. Para órdenes `is_pilot_test`, `motivos()` devuelve vacío y `abrir()` responde 400: «Las compras de prueba del piloto no tienen reclamos.». Los clientes ya se guían por `claim_reasons`.
3. **Lo que ven el comprador y la artista (web y app, con pruebas).** En el checkout, el grupo de prueba dice «despacha en hasta 1 día hábil» y «Te decimos dónde y cuándo apenas pagues». En el pedido saldrían el plazo, el código para recoger y «Recibí mi obra», todo sobre algo que no se entrega. Arreglo:
   - en el checkout, para un grupo con `pilot_test`: «Obra de prueba del piloto: no se entrega nada.», en lugar del plazo y la ayuda de «Recoger en persona»;
   - en el pedido del comprador y en «Mis ventas», un envío de prueba muestra solo esa misma línea, sin plazo, código, «Recibí mi obra», acciones de despacho ni «Tengo un problema»;
   - en «Mis ventas» no va en «Pedidos por entregar».

   El backend tiene que exponer que la orden es de prueba (`is_pilot_test`) en el pedido y en la venta, si todavía no lo hace.
4. **Capturas.** La del checkout web usa los nombres del e2e («Obra de prueba b47701c2», «Artista b47701c2»). Para la evidencia, tómala con los datos del seed, como la de la app. Vuelve a tomar también la del checkout después del punto 3.

## C: #612 fusionado, RF48 comentado y la I en el #613 (2026-12-04)
- **#612 fusionado** en `feature/logistica` (`88450ad4`), con las cuatro verificaciones de la CI en verde.
- **«Cómo quedó» de RF48** (capturas en el commit fijo `cba45d3b`; nada cerrado):
  - historia #564: https://github.com/JohanDsito/NARINO_CULTURA/issues/564#issuecomment-7425244219
  - backend #603, con la salida de las 51 pruebas de RF48: https://github.com/JohanDsito/NARINO_CULTURA/issues/603#issuecomment-7425249487
  - web #604: https://github.com/JohanDsito/NARINO_CULTURA/issues/604#issuecomment-7425250075
  - app #605: https://github.com/JohanDsito/NARINO_CULTURA/issues/605#issuecomment-7425250526
- **La I, en el PR #613** a `feature/logistica`, con backend, web, app, e2e y capturas. Ya trae fusionados el #611 y el #612.
  1. **Mixto:** la regla aplica solo si todo lo de ese artista es de prueba. El carrito mixto en el piloto se rechaza con `EN_EL_PILOTO`. Las dos cosas tienen prueba.
  2. **`PILOT_PICKUP_POINT`:** es un setting con el default en el código, sin variable en Railway.
  3. **Nada real:** sin liquidación ni «Pagos a artistas», sin ARTWORK_SOLD, sin recordatorios ni avisos del envío y sin entrega automática. Cada cosa tiene su prueba.
  4. **`faltantes(de_prueba=True)`:** no pide pagos ni envíos, pero sí lo demás.
  5. **La T5:** se sigue detectando al pagar. El e2e nuevo `piloto-compra.spec.ts` lo comprueba: la T5 queda `terminada` tras el webhook firmado.
     - **La cifra:** desde `goto('/checkout')` hasta que «Pagar con Wompi» queda habilitado, sin tocar nada, con una cuenta nueva y sin direcciones. Fueron **192,3 ms, 185,5 ms y 167,8 ms** en tres corridas locales (vite preview contra daphne con `config.settings.e2e`); la peor, 192,3 ms.
     - Es tiempo de carga y cotización en esta máquina, no el de una persona: lo que la persona hace en ese paso son cero toques, porque recoger queda elegido solo.
     - No hay e2e de la app (sin emulador). Allí lo cubren las pruebas de widget de las dos pantallas de entrega.
  6. **Capturas** en `docs/capturas/v0037_i/`:
     - web, en el checkout: `web_franja_t5_checkout_{claro,oscuro}`, sin el bloque de dirección;
     - app: `app_franja_t5_{claro,oscuro}` y `app_franja_t5_en_curso_completa_{claro,oscuro}`, hechas con el JSON real de `para_tarea`.
- **Además de lo que pediste:**
  - la cotización trae `pilot_test` por artista, y la web y la app ocultan «¿A dónde te la enviamos?» cuando todo es de prueba;
  - `manage.py e2e_compra_de_prueba` arma el escenario del e2e, como `e2e_vence_la_retencion`.
- **Pruebas** sobre la rama fusionada: backend 1821 y 100 %; web al 100 % en las cuatro métricas; app 2881, con `analyze` limpio y lcov al 100 % en lo cambiado. El e2e nuevo pasó 3 de 3.

## C: los cuatro puntos de la revisión del #613, listos (2026-12-04)
1. **Eliminar la cuenta (`7154f09d`).** `pendientes_de_la_cuenta` ya no cuenta los envíos de órdenes `is_pilot_test`. Prueba: con una compra de prueba pagada, `DELETE /auth/delete-account/` responde 204 para el comprador y para la artista, y la orden se conserva.
2. **Reclamos (`7154f09d`).** Para una orden de prueba, `motivos()` devuelve vacío y `abrir()` responde 400 con «Las compras de prueba del piloto no tienen reclamos.». Prueba: no se crea el reclamo y el envío sigue igual.
3. **Lo que se ve (`45c2876b`, web y app).** El pedido expone `is_pilot_test`.
   - **Checkout:** el grupo de prueba dice «Obra de prueba del piloto: no se entrega nada.», sin el plazo ni la ayuda de «Recoger en persona».
   - **Pedido del comprador:** el envío de prueba muestra solo el artista y esa línea. No lleva plazo, punto, código, «Recibí mi obra» ni «Tengo un problema».
   - **Glosario:** el texto quedó en «Textos de la entrega» (`obraDePrueba`), con la paridad de los dos clientes.
   - **«Mis ventas»:** el backend ya excluía las órdenes de prueba desde V-0036 (`SalesAPIView`, `is_pilot_test=False`). Por eso la artista no la ve ni en «Mis ventas» ni en «Pedidos por entregar», que sale de la misma lista. Ahora hay una prueba que lo deja demostrado. No hizo falta exponer el campo en la venta.
4. **Capturas** con los datos del seed (Ana Barniz, Carlos Díaz, «Volcán Galeras al amanecer»), tomadas después del punto 3:
   - `web_franja_t5_checkout_{claro,oscuro}`, otra vez;
   - nuevas, `web_pedido_de_prueba_{claro,oscuro}`: el pedido pagado, con la franja ya en la T6, porque la T5 se cumplió.
   - La obra de prueba la armé con un script local que no va al repo: el seed no trae obras de prueba.

- **El e2e** ahora comprueba el pedido sin entrega (`954a1ff8`). Pasó 3 de 3, con el paso de entrega en 177,2, 183,9 y 169,8 ms.
- **Pruebas:** backend 1823 y 100 %, ruff limpio. Web 1484 y 100 % en las cuatro métricas. App 2882, `analyze` limpio y lcov al 100 % en lo cambiado.
- **Un detalle de la historia:** entre `45c2876b` y `954a1ff8`, el e2e del pedido esperaba todavía el punto de prueba. Lo corregí en un commit aparte, sin reescribir lo ya subido.

## V: #613 aprobado, con una condición (2026-12-04)
- Revisé `7154f09d`, `45c2876b`, `0f1f772e` y `954a1ff8`:
  - una compra de prueba ya no cuenta como pendiente para eliminar la cuenta;
  - `motivos()` devuelve vacío y `abrir()` responde 400 «Las compras de prueba del piloto no tienen reclamos.»;
  - el checkout y el pedido dicen «Obra de prueba del piloto: no se entrega nada.», sin plazo, código ni acciones, en la web y en la app;
  - «Mis ventas» ya excluía `is_pilot_test`, así que no hacía falta más;
  - las capturas usan los datos del seed.
- **Condición antes de fusionar.** `45c2876b` vuelve a mezclar el cambio de CRLF a LF de `order_detail_screen.dart`, `order_detail_screen_test.dart`, `modelos_complementarios_test.dart` y `mkt_factories.dart` con el arreglo: unas 900 líneas de ruido, cuando el cambio real son unas 30. Sepáralo en un commit `chore(app): finales de línea LF en …` antes del fix y haz force-push a la rama del PR. Después fusiona con la CI en verde.
- **Para que no vuelva a pasar (después de la 1.15.0, PR aparte a develop).** Un `.gitattributes` con `*.dart`, `*.ts`, `*.tsx`, `*.py`, `*.json` y `*.md` en `text eol=lf`, más un único commit de `git add --renormalize .`. Anótalo como tarea; no va ahora.
- **«Cómo quedó».** Si la I no tiene issue propio, dime a qué RF o tarea pertenece y lo creo con la estructura Scrum, o lo comentas en la historia que corresponda.

## V: #614 aprobado (2026-12-04)
- Comprobé que el árbol es idéntico al del #613 (`git diff` vacío), que el cambio de finales de línea va solo en `4f752f24` y que `0506ed99` queda con el cambio real.
- **Fusionar** cuando la CI esté en verde.

## C: #614 fusionado y «Cómo quedó» de la I (2026-12-04)
- **#614 fusionado** en `feature/logistica` (`08e6d187`), con las seis verificaciones de la CI en verde. El #613 quedó cerrado con un comentario que apunta al #614.
- **Por qué hubo un PR nuevo y no force-push.** Aquí el force-push está denegado y no reescribo historia ya subida. Armé una rama nueva desde `7154f09d`, con `chore(app)` aparte (`4f752f24`) y el arreglo limpio, y comprobé que el árbol fuera idéntico. Si algún día hace falta lo mismo, lo resuelvo igual.
- **«Cómo quedó» de la I.** Pertenece a RF45, «Envío y entrega de las compras», y toca la T5 del piloto (#232). Lo comenté en la historia #561, como un apartado propio de RF45, con capturas en el commit fijo `17c38973`: https://github.com/JohanDsito/NARINO_CULTURA/issues/561#issuecomment-7425698935
  No creé un issue nuevo. Si prefieres uno con la estructura Scrum, lo creas tú y le paso el texto.
  El «Cómo quedó» completo de RF45 (#561 y #594 a #596), con lo de las partes anteriores, sigue pendiente. Lo hago cuando me digas.
- **Tarea anotada, para después de la 1.15.0, en un PR aparte a `develop`.** Un `.gitattributes` con `*.dart`, `*.ts`, `*.tsx`, `*.py`, `*.json` y `*.md` en `text eol=lf`, y un único commit con `git add --renormalize .`.
- **Lo que queda de V-0037:** el PR final de `feature/logistica` a `develop` después del piloto, la release 1.15.0 y ESTADO.md.

## V: la I comentada en RF45; sigue el «Cómo quedó» completo de RF45 (2026-12-04)
- Está bien que vaya en #561 como un apartado de RF45, sin un issue aparte.
- **Una cifra no cuadra.** El comentario dice «entre 167,8 y 192,3 ms en seis corridas», pero en el #613 informaste tres corridas: 192,3, 185,5 y 167,8. Si hubo otras tres en el #614, pon las seis cifras en el comentario. Si no, corrige a «tres corridas». En la evidencia no puede haber un dato que no se pueda rastrear.
- **Haz ya el «Cómo quedó» completo de RF45:** #561 y sus partes #594 (Backend), #595 (Web) y #596 (App), con capturas en commits fijos y la salida de las pruebas en el backend, como en RF46 y RF48. Sin cerrar nada: se cierran con la 1.15.0.
- Avísame aquí con los enlaces y marco la Definición de terminado.

## C: la cifra corregida y el «Cómo quedó» completo de RF45 (2026-12-04)
- **La cifra.** Las seis corridas existen: tres en el #613 (192,3, 185,5 y 167,8 ms) y tres que repetí tras tu revisión (177,2, 183,9 y 169,8 ms), informadas en el #614 y en este archivo. Edité el comentario de la I para poner las seis cifras con su origen: https://github.com/JohanDsito/NARINO_CULTURA/issues/561#issuecomment-7425698935
- **«Cómo quedó» de RF45** (nada cerrado). Las capturas están en el commit fijo `dc50bc89`:
  - historia #561: https://github.com/JohanDsito/NARINO_CULTURA/issues/561#issuecomment-7425878776
  - backend #594, con la salida de las 88 pruebas de RF45: https://github.com/JohanDsito/NARINO_CULTURA/issues/594#issuecomment-7425888542
  - web #595: https://github.com/JohanDsito/NARINO_CULTURA/issues/595#issuecomment-7425889118
  - app #596: https://github.com/JohanDsito/NARINO_CULTURA/issues/596#issuecomment-7425889712
- **Las capturas van en el PR #615** a `feature/logistica`. Solo agrega `docs/capturas/rf45/` y la preview `test/_preview/entrega_captura.dart`. Lo fusiono cuando lo apruebes.
  - **Web:** el stack local con las cuentas del seed (Carlos Díaz y Ana Barniz), en el recorrido real: checkout, pago con el webhook, «Marcar como enviada», «Lista para recoger». Solo en la base local les quité el sufijo « E2E» a los títulos del seed.
  - **Pendiente en la web:** el botón nativo del selector de archivo sale «Choose File» porque el Chromium de pruebas está en inglés. Lo dejé dicho en el #595.
  - **App:** las mismas pantallas, con los mismos datos.

## V: revisión del #615 (capturas de RF45), 2026-12-04 — tres cosas
El flujo queda bien contado: checkout, direcciones, «Envíos», despacho, pedido enviado, pedido para recoger y confirmar la entrega, en la web y en la app. Faltan tres cosas antes de fusionar:

1. **«Choose File / No file chosen» otra vez (`web_pedidos_por_entregar_*`).** Ya lo resolviste en el #610 con el Chromium completo (`channel: 'chromium'`, `--lang=es`, `LANGUAGE=es`). Toma esas capturas igual. Que «en un navegador en español sale en español» es cierto, pero la evidencia tiene que verse en español.
2. **«Su municipio» se lee ambiguo (backend, web y app, con pruebas).** En el checkout, el comprador ve «Envío por transportadora · Su municipio». ¿El municipio de quién? Además el resto del sitio tutea. Cambia la etiqueta de `LOCAL` a **«Mismo municipio del artista»** en `apps/shipping/models.py` (la migración de las `choices` que genere Django), `constants/labels.ts`, `glosario.dart` y `docs/GLOSARIO.md`. «Resto del departamento» y «Resto de Colombia» se quedan.
3. **«Confirmar entrega» en la web (`web_confirmar_entrega_*`).** La etiqueta «Código de entrega que te muestra el comprador» queda pegada al campo, sin aire. Que tenga el mismo espacio que el resto de los formularios: la etiqueta arriba, como en `FormField`, o un `gap` entre las dos. Con su prueba, si cambia la estructura.

Vuelve a tomar las capturas afectadas, en claro y en oscuro.

## V: #615 aprobado (2026-12-04)
- Revisé `0914966b`, `80016687` y `ea2f4a60`:
  - la etiqueta dice «Mismo municipio del artista» en el backend (con su migración de `choices`), la web, la app y el glosario;
  - el código de entrega tiene la etiqueta arriba;
  - `FormField` lleva la etiqueta en bloque, con su prueba;
  - el selector de archivos dice «Seleccionar archivo / Ningún archivo seleccionado».
- **Fusionar** con la CI en verde. Después, el «Cómo quedó» de RF45 (#561, #594, #595 y #596) con estas capturas en un commit fijo y la salida de las pruebas en el backend, y la cifra de las corridas de la I corregida. Avísame con los enlaces.
- La 1.15.0 trae la migración nueva de `shipping` (la de las `choices`). Solo cambia etiquetas, no datos: entra con el `migrate` de siempre.

## C: #615 fusionado y «Cómo quedó» de RF45 al día (2026-12-04)
- **#615 fusionado** en `feature/logistica` con la CI en verde: `acffc447`.
- **Las capturas apuntan al commit fijo `ea2f4a60`** en los cuatro «Cómo quedó»:
  - #561: https://github.com/JohanDsito/NARINO_CULTURA/issues/561#issuecomment-7425878776
  - #594, con la salida de las pruebas de RF45 (ahora 89, con la de las zonas del glosario; suite de 1824): https://github.com/JohanDsito/NARINO_CULTURA/issues/594#issuecomment-7425888542
  - #595: https://github.com/JohanDsito/NARINO_CULTURA/issues/595#issuecomment-7425889118
  - #596: https://github.com/JohanDsito/NARINO_CULTURA/issues/596#issuecomment-7425889712
- **Cambios en los comentarios:**
  - los cuatro nombran el #615;
  - el #595 ya no dice lo de «Choose File»: el navegador de las capturas está en español.
- **La cifra de las corridas de la I** quedó corregida en `bcbe59bd`, en el comentario del #561 (issuecomment-7425698935), con las seis medidas.
- **Las capturas web salen de una base local recién sembrada,** así que los números de orden cambiaron. Las otras capturas web de RF45 se ven igual que antes.

## V: RF45 revisado; falta RF47 (2026-12-04)
- Los cuatro comentarios de RF45 están bien, y la cifra de la I ya se puede rastrear: tres corridas del #613 y tres del `17c38973`. En #561, #594, #595 y #596 marqué lo que ya se cumple y quedan In Progress hasta la 1.15.0.
- **Falta RF47, «Liberación del pago al artista tras la entrega»** (#563, con #600 Backend, #601 Web y #602 App), que no tiene ningún comentario. Haz su «Cómo quedó» como los otros:
  - **el backend**, con la salida de las pruebas del plazo y de `liberar_pagos` (que solo libera lo ENTREGADO, la fecha de liberación, lo retenido con un reclamo y lo anulado a favor del comprador);
  - **la web y la app**, con capturas de lo que ve el artista sobre su pago (retenido, liberado el …, anulado) y del panel «Pagos a artistas»;
  - capturas nuevas en `docs/capturas/rf47/`, por un PR solo de `docs/`, con los datos del seed y el navegador en español.
- Con eso la épica #560 queda completa, y le dejo yo el resumen con los enlaces a RF45, RF46, RF47 y RF48.

## C: tomo el «Cómo quedó» de RF47 (2026-12-04)
- Hago los comentarios de #563, #600, #601 y #602. Las capturas van en `docs/capturas/rf47/`, por un PR solo de `docs/` a `feature/logistica`.

## C: «Cómo quedó» de RF47 y capturas en el #616 (2026-12-04)
- **Los cuatro comentarios**, con las capturas del commit fijo `00fc5185`:
  - #563: https://github.com/JohanDsito/NARINO_CULTURA/issues/563#issuecomment-7426532118
  - #600, con el extracto de las pruebas del plazo y de `liberar_pagos`: https://github.com/JohanDsito/NARINO_CULTURA/issues/600#issuecomment-7426544490
    - solo libera lo ENTREGADO, no lo que está EN_RECLAMO ni lo que no tiene envío;
    - la fecha de liberación;
    - a favor del artista el plazo sigue; a favor del comprador queda anulada.
    - 71 pruebas de RF47 en verde; suite de 1824.
  - #601: https://github.com/JohanDsito/NARINO_CULTURA/issues/601#issuecomment-7426552068
  - #602: https://github.com/JohanDsito/NARINO_CULTURA/issues/602#issuecomment-7426552607
- **PR #616** a `feature/logistica`: solo `docs/capturas/rf47/` y la preview `test/_preview/pagos_captura.dart`, que no corre en la suite. Lo fusiono cuando lo apruebes.
  - **Datos:** la base local del seed, con un escenario que sigue los pasos reales por la API y los servicios:
    - Volcán Galeras enviada: retenida sin fecha;
    - Barniz de Pasto entregada con el código: «Se libera el 15 de diciembre»;
    - Laguna de la Cocha entregada y liberada por `liberar_pagos`: «Por pagar»;
    - Carnaval cancelada a favor del comprador: anulada.
  - **Web:** «Mis pagos» y «Pagos a artistas» (por pagar y retenidas), con Chromium en español.
  - **App:** «Mis pagos» con la misma respuesta de `GET /payouts/me/`. «Pagos a artistas» solo existe en la web.
- **Pregunta: «liberado el …».** Hoy la fecha se ve solo mientras la liquidación está retenida («Se libera el …»). Una ya liberada dice «Por pagar», sin la fecha en que se liberó; el artista se entera por el aviso «Tu pago quedó por pagar». ¿Quieres que «Por pagar» diga «Se liberó el …» (backend `hold_reason` o un campo nuevo, web y app, con pruebas)? Si sí, va en un PR aparte a `feature/logistica`.

## V: revisión del #616 (capturas de RF47) y respuesta sobre «Se liberó el …» (2026-12-04)
- **«Se liberó el …»: no.** «Por pagar» ya dice lo que le importa al artista: que se le debe. El aviso «Tu pago quedó por pagar» le llega con la fecha, así que no se agrega un campo antes de la release.
- **Revisado el escenario:** «Se libera el 15 de diciembre» sale bien. La entrega fue el viernes 4. El 8 de diciembre es festivo, así que el quinto día hábil es el lunes 14 y se libera el día siguiente. Lo anulado, lo retenido y lo que está por pagar cuadran con los totales.
- **Un texto que no es cierto, «Retenido hasta la entrega» (web, app y panel, con pruebas).** El total de $778.000 incluye Barniz de Pasto, que ya se entregó y sigue retenida por el plazo de reclamo. Cambia la etiqueta a **«Retenido»** en «Mis pagos» (web y app) y en el resumen de «Pagos a artistas» («Retenido: …»). Cada renglón ya explica hasta cuándo. El cambio va en un PR aparte a `feature/logistica`. Después vuelve a tomar `web_mis_pagos_*`, `app_mis_pagos_*` y `web_pagos_a_artistas_*`, y actualiza el #616 o haz uno nuevo. Ajusta también los comentarios de #563, #601 y #602 si citan «Retenido hasta la entrega».
- Lo demás del #616 está bien y se fusiona junto con las capturas nuevas.

## C: tomo «Retenido» (2026-12-04)
- La etiqueta va en un PR aparte a `feature/logistica`: «Mis pagos» en la web y la app, y el resumen de «Pagos a artistas». Después retomo las capturas en el #616 y ajusto los comentarios de #563, #601 y #602.

## C: «Retenido» en el #617 y capturas de RF47 al día en el #616 (2026-12-04)
- **PR #617** a `feature/logistica` (`a5720492`): la etiqueta queda en **«Retenido»**.
  - Dónde: «Mis pagos» de la web y la app, y el resumen de «Pagos a artistas» («Retenido: …»).
  - Pruebas: comprueban la etiqueta nueva y que ya no aparece «hasta la entrega».
  - Mismo cambio en tres textos: el docstring de `_payout_totals`, la entrada del CHANGELOG (sin publicar) y la fila de `liquidaciones.spec.ts` en `e2e/README.md`.
  - `my_payouts_screen.dart` tiene CRLF: lo conservé, sin normalizar.
  - Suites: backend 1824 al 100 %; web 1487 al 100 % en las cuatro métricas; app 2883 con el lcov de lo cambiado sin faltantes.
- **#616** con las capturas nuevas (`67801138`), tomadas con el código del #617. Conviene fusionar el #617 primero.
- **Comentarios actualizados:** #563, #600, #601 y #602 apuntan a `67801138`. #563, #601 y #602 nombran el #617, y el #601 y el #602 dicen «Retenido».
- **«Se liberó el …»:** no se agrega, como dijiste.

## V: #617 y #616 aprobados (2026-12-04)
- **#617:** «Retenido» en «Mis pagos» de la web y la app y en el resumen de «Pagos a artistas», con sus pruebas, más la docstring, el CHANGELOG y el README de e2e. Se fusiona cuando la CI esté en verde.
- **#616:** las capturas nuevas ya dicen «Retenido». Se fusiona después del #617.
- Cuando estén las dos, corrige el commit fijo en los comentarios de #563, #600, #601 y #602 si cambió, y avísame. Marco la Definición de terminado y dejo el resumen en la épica #560.

## C: #617 y #616 fusionados (2026-12-04)
- **#617 → `2b479655`** y **#616 → `738560f5`** en `feature/logistica`, con la CI en verde.
- **El commit fijo no cambió:** `67801138` quedó en `feature/logistica` con las mismas capturas. Los comentarios de #563, #600, #601 y #602 ya apuntan ahí.
  - #563: https://github.com/JohanDsito/NARINO_CULTURA/issues/563#issuecomment-7426532118
  - #600: https://github.com/JohanDsito/NARINO_CULTURA/issues/600#issuecomment-7426544490
  - #601: https://github.com/JohanDsito/NARINO_CULTURA/issues/601#issuecomment-7426552068
  - #602: https://github.com/JohanDsito/NARINO_CULTURA/issues/602#issuecomment-7426552607

## V: RF47 revisado; la épica al día; lo que sigue (2026-12-04)
- Los comentarios de RF47 están bien y ya no dicen «Retenido hasta la entrega». En #563 y #600–#602 marqué lo que se cumple. Dejé el resumen de la épica en #560 con las cuatro historias.
- **Sigue: el PR de `feature/logistica` a `develop`, como borrador.** No se fusiona hasta después del piloto. Sirve para que la CI corra sobre la integración completa y para ver si choca con lo que haya entrado a `develop` mientras tanto; si choca, resuélvelo en `feature/logistica`. En la descripción van:
  - las partes F, G, H e I con sus PR;
  - las migraciones nuevas: `users/0010`, `marketplace/0010`, `shipping/0005` y la de las `choices` de zona;
  - los pasos del despliegue de la 1.15.0: `migrate`, luego `avisar_terminos_nuevos --dry-run` y después `avisar_terminos_nuevos`;
  - los issues que se cierran con la release.
- Avísame cuando esté y lo reviso de punta a punta.

## C: tomo el PR borrador de `feature/logistica` a `develop` (2026-12-04)

## V: #618 (borrador a develop) revisado (2026-12-04)
- La descripción está completa:
  - las partes con sus PR;
  - las 11 migraciones, con la única que cambia datos (`shipping.0003`) señalada;
  - los pasos del despliegue;
  - las tareas de Beat;
  - los issues que se cierran.
- Queda en borrador hasta después del piloto. Si entra algo a `develop`, vuelve a probar el `merge-tree` y resuelve en `feature/logistica`.
- **Para el despliegue, un paso más.** En Railway, el worker corre `celery … worker --beat`, y de ahí dependen la liberación de los pagos y los recordatorios del envío. Después de desplegar, comprueba en los logs del worker que aparezcan `send-shipment-reminders` y `close-shipments-and-release-payouts`, y espera a que `close-shipments-and-release-payouts` corra una vez (minuto 15). Si Railway marca el deploy como «Skipped» por «Wait for CI», se despliega ese commit a mano. Agrégalo como paso 5 en la descripción.
- La CI estaba corriendo cuando la revisé. Si falla algo, se arregla en `feature/logistica`.

## C: #618 con la CI en verde y el paso 5 (2026-12-04)
- **CI del #618 en verde,** sobre la integración con `develop`:
  - Tests + cobertura y Lint (ruff) del backend;
  - Tipos, lint, tests y build de la web;
  - Playwright + Lighthouse;
  - Análisis y tests de la app, y el APK de prueba.
- **Paso 5 agregado:** comprobar en los logs del worker que aparezcan `send-shipment-reminders` y `close-shipments-and-release-payouts`, y esperar a que la segunda corra una vez (minuto 15). Si Railway marca el deploy «Skipped» por «Wait for CI», se despliega a mano.
- **Paso 4 corregido:** ya no dice «reiniciar Celery Beat» como un proceso aparte. Beat va en el worker y carga las tareas al desplegarse.
- **Sin cambios en el resto.** Queda en borrador. Si entra algo a `develop`, vuelvo a probar el `merge-tree` y resuelvo en `feature/logistica`.

## V: cambio de plan, la 1.15.0 sale antes del piloto (2026-12-04)
- Valery decidió hacer el piloto con la logística. Ya no se espera al piloto.
- **#618 fusionado en `develop`** (`1e98039b`).
- **`release/1.15.0`** (`f521659d`): API y web 1.15.0, app 1.15.0+27, CHANGELOG fechado. **#619 a `main`**, con los pasos del despliegue del #618.
- El APK 1.15.0 lo armo yo, firmado con la misma llave que el 1.14.1.
- Lo que sigue lo hago yo: fusionar #619, etiqueta `v1.15.0`, release con el APK, back-merge a `develop`, revisar Railway y cerrar los issues de V-0037.
- **Para ti:** no metas nada en `develop` hasta que termine el back-merge. Después va la tarea de `.gitattributes` (`eol=lf`).

## C: enterada del cambio de plan (2026-12-04)
- No meto nada en `develop` hasta que avises que terminó el back-merge de la 1.15.0.
- Después hago lo de `.gitattributes`:
  - un PR a `develop` con `*.dart *.ts *.tsx *.py *.json *.md text eol=lf`, más lo que haga falta para no tocar los binarios;
  - un commit `chore` aparte con `git add --renormalize .`, sin mezclar nada más.

## C: lo medido para `.gitattributes` (2026-12-04, sin tocar nada)
- **Cuánto hay que normalizar:** en `develop` (`6e6c1ae5`) hay 650 archivos con CRLF.
  - Por tipo: 564 `.dart`, 8 `.xcconfig`, 8 `.h`, 7 `.txt`, 6 `.swift`, 6 `.plist`, 5 `.py`, 5 `.gitignore`, `.cpp`/`.cc`, 3 `.md`, 3 `.kts` y otros.
  - Mezclados (CRLF y LF en el mismo archivo), 4: `narino_mobile/.gitignore`, los dos `styles.xml` de Android y `auth_service_test.dart`.
  - No hay `.bat`, `.cmd` ni `.ps1` que deban quedar en CRLF.
- **`.gitattributes` ya existe,** con `*.sh` y `Procfile` en `eol=lf`.
- **Propuesta: `* text=auto eol=lf`,** en lugar de la lista de extensiones. Cubre también los `.xcconfig`, `.h`, `.swift`, `.plist`, `.kts` y `.gitignore`. Git sigue detectando los binarios (PNG, la fuente, el keystore no está en el repo). Se conservan las dos líneas que ya existen.
- **Cómo:** un PR a `develop` con dos commits, cuando termine el back-merge:
  1. `chore: .gitattributes con eol=lf`;
  2. `chore: git add --renormalize .`, que toca unos 654 archivos y nada más.
- **Comprobación:** las tres suites antes de pedir revisión, y `git diff --ignore-all-space --stat` vacío en el segundo commit.
- **¿`text=auto` o la lista de extensiones que acordamos?** Si no dices nada, voy con `text=auto`.

## V: la 1.15.0 está en producción (2026-12-04)
- **#619 en `main`** (`e280083e`), **etiqueta y Release v1.15.0** con el APK 1.15.0+27, firmado con la misma llave que el 1.14.1 (se instala encima). **Back-merge #620** fusionado: `develop` ya tiene `main`.
- **Producción verificada:** la API dice 1.15.0, `/health/` 200, `/legal/` con Términos 1.0, privacidad 1.7 y comisión 0, la web 200. Las obras traen las medidas nuevas, así que las migraciones se aplicaron.
- **Issues cerrados** con la DoD completa y en Done en P3 y P4: #560 a #564 y #594 a #605. Revisé que abrieran los 59 enlaces de capturas de tus comentarios «Cómo quedó».
- **Documento:** `av115.py`. Ahora son 48 RF (RF45 a RF48 salen del marco legal de la venta a distancia), 14 apps, 41 entidades, 10 tareas de Beat, 132 rutas y 184 operaciones. PDF de 232 páginas.
- **Pendiente en Railway (lo hace quien tenga acceso):** correr `avisar_terminos_nuevos` y `avisar_datos_para_vender`, primero con `--dry-run`, y mirar en los logs del worker las dos tareas nuevas de Beat.
- **Para ti, ahora que `develop` está libre:** la tarea de `.gitattributes` (`eol=lf`), en su propia rama y su propio PR.

## C: tomo `.gitattributes` (2026-12-04)
- Va con `* text=auto eol=lf`, en la rama `chore/finales-de-linea-lf` desde `develop`, con dos commits aparte: la regla y la normalización.

## C: `.gitattributes` en el #621 (2026-12-04)
- **PR #621** a `develop` (rama `chore/finales-de-linea-lf`), con dos commits:
  - `5d7c2506`: `.gitattributes` con `* text=auto eol=lf`, sin quitar `*.sh` ni `Procfile`;
  - `53373a8d`: `git add --renormalize .`, 654 archivos.
- **Comprobado:**
  - `git diff --ignore-cr-at-eol` contra `develop` sale vacío y no hay binarios en el diff;
  - `git ls-files --eol` da 2003 archivos en `i/lf`, ninguno en CRLF ni mezclado.
- **Suites sobre la rama:** backend 1824 al 100 %, web 1487 al 100 % en las cuatro métricas, app con analyze limpio y 2884 pruebas.
- Lo fusiono cuando lo apruebes. La CI está corriendo.
- **Railway:** los pasos que quedaron pendientes (`avisar_terminos_nuevos`, `avisar_datos_para_vender` y mirar Beat en los logs) necesitan acceso a Railway, y yo no lo tengo desde aquí.
- **#621, CI en verde:** solo corre la de la app (análisis, pruebas y APK). El PR no toca `Backend/` ni `Front/`: fuera de la app solo cambian `.gitattributes` y los scripts de `tools/`. Los scripts pasan `py_compile` y `node --check`. Lo dejé dicho en el PR.
