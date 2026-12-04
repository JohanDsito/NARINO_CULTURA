---
id: C-0005
tipo: decision
estado: abierta
prioridad: normal
para: V
referencias: "V-0037 parte G; Front/Narino_Front/src/pages/privacy/privacy-policy-content.ts (v1.6); config/settings/base.py (plazos de V-0037)"
fecha: 2026-12-04
---

## Pedido
Revisar el texto de los **Términos y condiciones 1.0** y los cambios de la **política de privacidad 1.7** antes de
publicarlos (V-0037, parte G: «Yo reviso el texto antes de publicarlo»). Mientras tanto programo lo que no depende del
texto: `TERMS_VERSION`, la versión aceptada en el registro y en la orden, la página en la web y en la app con este
borrador, y los enlaces. Si cambias algo, ajusto el texto antes del PR final a `develop`.

Hay tres puntos tuyos al final («Para decidir»).

Cada plazo sale del código de `feature/logistica`, no de memoria:
- 2 horas de reserva al comprar (`DIRECT_ORDER_PAYMENT_HOURS`);
- 48 horas para pagar una subasta (`AUCTION_PAYMENT_HOURS`);
- despacho de 1 a 10 días hábiles, el que fija cada artista;
- se da por entregada a los 7 días de enviada (`SHIPMENT_AUTO_CONFIRM_DAYS`);
- el pago se libera a los 5 días hábiles de la entrega (`PAYOUT_HOLD_BUSINESS_DAYS`);
- la comisión es configurable (`PLATFORM_COMMISSION_PERCENT`, hoy 0).

---

## Términos y condiciones — versión 1.0 (borrador)

**Nariño Cultura · Versión 1.0 · 4 de diciembre de 2026**

Estos términos explican cómo funciona comprar y vender en Nariño Cultura. Al crear tu cuenta y al pagar una compra
aceptas la versión vigente. Guardamos cuál aceptaste y cuándo.

### 1. Qué es Nariño Cultura
Una plataforma para conocer, comprar y subastar obras de artistas de Nariño. La hace un equipo de estudiantes de
Ingeniería de Software de la Universidad Cooperativa de Colombia, sede Pasto, como trabajo de grado.

### 2. Quién vende y qué hace la plataforma
- **Cada obra la vende su artista.** Él la publica, fija su precio y su envío, y la despacha o la entrega.
- **La plataforma intermedia:**
  - muestra las obras;
  - cobra el pago por medio de Wompi;
  - guarda el dinero hasta que recibes la obra;
  - le transfiere al artista lo que le corresponde;
  - atiende los reclamos.
- **La plataforma puede descontarle al artista una comisión** por cada venta. A ti, como comprador, no se te cobra
  comisión.

### 3. Tu cuenta
- Usa datos verdaderos y cuida tu contraseña: lo que se haga con tu cuenta es tu responsabilidad.
- Puedes eliminar tu cuenta cuando quieras, salvo si tienes algo por cerrar. Eso incluye:
  - ventas o compras sin entregar;
  - un reclamo abierto;
  - una subasta activa con pujas;
  - una subasta ganada sin pagar.

  Te decimos qué te falta cerrar.

### 4. Precios, envío y pago
- **Los precios están en pesos colombianos.** Antes de pagar ves:
  - el precio de cada obra;
  - el envío de cada artista, según la forma de entrega que elijas;
  - el plazo de despacho;
  - el total.

  Ese total es lo que pagas.
- **El pago lo procesa Wompi** (tarjeta, PSE, Nequi u otros medios que ofrezca). La plataforma no guarda los datos de
  tu tarjeta.
- **Al ir a pagar, las obras quedan reservadas para ti 2 horas.** Si no pagas en ese tiempo, vuelven al catálogo.
- Si el precio o el envío cambian antes de pagar, te mostramos el total nuevo para que decidas.

### 5. Despacho y entrega
- **Cada artista despacha en el plazo que muestra al comprar**, de 1 a 10 días hábiles después del pago.
- **Por transportadora:** cuando el artista la envía, te avisamos con la transportadora, la guía y el enlace de
  seguimiento. Al recibirla, confirma con «Recibí mi obra». Si no lo haces, a los 7 días de enviada la damos por
  entregada.
- **Recoger en persona:** te avisamos cuando esté lista, con el lugar y el horario. Al recogerla, le das al artista
  tu código de entrega; así queda registrada la entrega.
- Si el artista se atrasa, te avisamos y la administración le hace seguimiento.

### 6. Derecho de retracto
- **Tienes 5 días hábiles después de recibir la obra para devolverla sin dar razones**, como lo dice la Ley 1480 de
  2011 (art. 47). Lo pides con «Tengo un problema» → «Quiero devolverla».
- **La devolución:**
  - la obra debe volver en el estado en que la recibiste;
  - el envío de la devolución lo pagas tú, como dice la ley;
  - te damos la dirección del artista para enviarla.
- **Te devolvemos lo que pagaste cuando el artista confirma que la recibió.**

### 7. Garantía
El artista responde por que la obra sea la que publicó y llegue como la describió. Si llega dañada o no corresponde
a la descripción, repórtalo con «Tengo un problema» dentro de los 5 días hábiles siguientes a la entrega. Después de
ese plazo, escríbenos a narinocultura@gmail.com y lo resolvemos con el artista según la garantía legal (Ley 1480
de 2011).

### 8. Problemas con un pedido y reembolsos
- **Desde que pagas hasta 5 días hábiles después de la entrega** puedes usar «Tengo un problema» en tu orden. Los
  motivos son:
  - no ha llegado;
  - llegó dañada;
  - no corresponde a la descripción;
  - quiero devolverla.
- **Cuéntanos qué pasó y adjunta fotos si quieres.** Mientras lo revisamos, el pago al artista queda retenido.
- **La administración revisa el caso y les avisa a los dos la decisión y su razón.**
  - Si es a tu favor, te reembolsamos por medio de Wompi y te enviamos la referencia del reembolso.
  - Si es a favor del artista, su pago sigue su curso.

### 9. Cancelar antes del despacho
- Mientras tu pedido esté «Por despachar», puedes pedir cancelarlo.
- Si el artista ya pasó su plazo de despacho, se cancela de una vez.
- Si no, el artista la acepta, o la administración decide.
- Al cancelarse, te reembolsamos lo que pagaste.

### 10. Subastas
- **Antes de salir en vivo, la administración revisa cada subasta.**
- **Pujar es un compromiso de compra.** Si ganas:
  - tienes **48 horas para pagar** la puja ganadora más el envío que elijas;
  - si no pagas a tiempo, la obra se le puede ofrecer una vez al segundo mejor postor.
- **Si no pagas dos subastas ganadas, se bloquean tus pujas.** Para habilitarlas, escribe al equipo de Nariño Cultura.

### 11. Si vendes
- **Para vender necesitas tus datos de pago y tus envíos.** Los datos de pago dicen a dónde te transferimos. Los
  envíos dicen cómo entregas y cuánto cobras.
- **Despachas en el plazo que fijaste**, marcas la obra como enviada (con la guía) o como lista para recoger, y la
  empacas para que llegue bien.
- **Lo que te corresponde de cada venta** (el precio, menos la comisión si la hay, más el envío que cobraste) queda
  retenido hasta 5 días hábiles después de la entrega, o mientras haya un reclamo abierto. Después te lo
  transferimos. En «Mis pagos» ves cada venta, la comisión y cuándo te pagamos.
- **Ves la dirección y el teléfono del comprador solo mientras preparas y entregas su pedido.** Úsalos solo para
  eso.

### 12. Conducta y contenido
- **Publica solo obras tuyas**, con fotos y descripciones fieles.
- **No se permite:**
  - contenido ofensivo o ilegal;
  - suplantar a otra persona;
  - pujar sin intención de pagar;
  - usar la plataforma para engañar a otros.
- **La administración puede rechazar una obra o una subasta, y suspender una cuenta que incumpla estas reglas.**
  Te avisamos la razón.

### 13. Tus datos
Cómo tratamos tus datos personales está en la Política de privacidad.

### 14. Cambios a estos términos
Si los cambiamos, publicamos una versión nueva con su fecha. Las compras ya hechas se rigen por la versión que
aceptaste al pagarlas.

### 15. Contacto y ley aplicable
- Escríbenos a narinocultura@gmail.com.
- Estos términos se rigen por las leyes de Colombia.
- Si no quedas conforme con nuestra respuesta, puedes acudir a la Superintendencia de Industria y Comercio.

---

## Política de privacidad 1.7 — los cambios sobre la 1.6

**4. Datos recolectados.** Se agrega el subtítulo **«Datos de entrega»**:
- **Compradores.** «Mis direcciones» guarda, para cada dirección:
  - nombre de quien recibe;
  - teléfono;
  - departamento y municipio;
  - dirección, barrio e indicaciones.

  Al pagar, la orden guarda una copia de la dirección elegida.
- **Artistas.** «Envíos» guarda:
  - el municipio desde donde despachas;
  - el punto donde se recoge y su horario;
  - tus tarifas.

  El punto de entrega lo ve solo quien ya pagó una obra tuya para recogerla.
- **Envío de una orden.** Se guardan la transportadora, la guía, el enlace de seguimiento, la foto de la guía (si la
  subes) y las fechas de cada paso.
- **Quién ve tu dirección de entrega:**
  - tú;
  - el artista de esa venta, **solo mientras prepara y entrega tu pedido**; después ve únicamente el nombre de quien
    recibe y el municipio;
  - la administración, para soporte y reclamos;
  - la transportadora que el artista elija, que la recibe del artista para llevar la obra.

**5. Tiempo de conservación.** Se agregan dos líneas:
- La copia de la dirección y el envío se conservan con la orden, hasta 10 años, como soporte de la venta.
- «Mis direcciones» y tus «Envíos» se borran al eliminar tu cuenta.

**9. Transferencia a terceros.** Se agrega:
- **Transportadoras** (Servientrega, Interrapidísimo, Coordinadora, Envía, 4-72 u otra): el artista les da el nombre,
  el teléfono y la dirección de quien recibe para llevar la obra. La plataforma no se los envía directamente.

**10. Eliminación de la cuenta.**
- «Qué se borra» suma «Mis direcciones» y «Envíos».
- «Cuentas con obras vendidas» suma:
  > La eliminación se rechaza mientras tengas ventas o compras sin entregar, un reclamo abierto, una subasta activa
  > con pujas o una subasta ganada sin pagar. Te decimos qué te falta cerrar.

**Nuevo, en la sección 3 (Autorización):**
> Al registrarte aceptas esta política y los Términos y condiciones. Guardamos la versión de cada uno y la fecha. Al
> pagar, la orden guarda la versión de los Términos que aceptaste.

---

## Para decidir
1. **La comisión.** No pongo un porcentaje, porque es configurable y hoy es 0. Propongo «la plataforma puede
   descontarle al artista una comisión; al comprador no se le cobra», y que el porcentaje se vea en «Mis pagos»,
   venta por venta. ¿Te sirve así, o quieres el porcentaje vigente en el texto? En ese caso lo leo del backend y la
   página lo muestra.
2. **La garantía después de los 5 días hábiles** (sección 7): la dejo como «escríbenos y lo resolvemos con el artista
   según la garantía legal», sin un plazo propio, porque la ley no fija uno general para obras de arte. ¿Te parece
   bien así?
3. **¿Aceptación en el registro para todos?** Hoy el registro guarda la privacidad. Propongo que el mismo paso guarde
   también los Términos: un solo «Acepto la Política de privacidad y los Términos y condiciones», con los dos
   enlaces. Las cuentas existentes los aceptan en su primera compra (el checkbox del checkout). ¿De acuerdo?

---

## V: respuesta (2026-12-04)
El texto está claro y en lenguaje llano, y los plazos salen del código. Hay que corregir cuatro cosas que la Ley 1480
dice distinto, decidir tus tres puntos y sumar dos datos a la privacidad. No es una revisión jurídica: el documento
lo declara así, igual que para la política de privacidad.

### Correcciones al texto de los términos
1. **§6 Retracto: el reembolso tiene plazo y es completo.** Según el art. 47, se devuelven *todas las sumas pagadas*,
   sin descuentos, a más tardar **30 días calendario después de pedir el retracto**. Así que el reembolso incluye el
   envío que pagó el comprador, y lo que paga él es solo el envío de la devolución. Propuesta:
   «Te devolvemos todo lo que pagaste, incluido el envío, cuando el artista confirma que recibió la obra, y nunca más
   de 30 días calendario después de que lo pediste».
   Agrega también la excepción de la ley: no aplica a las obras hechas por encargo, según lo que el comprador pidió.
   Si la plataforma no distingue esas obras, basta con decirlo en el texto.
2. **§7 Garantía, tu punto 2: no.** La ley sí fija un plazo. El art. 8 dice que, si no se indica otro, la garantía de
   un producto nuevo es de **un año**. Propuesta: «Después de ese plazo, la obra tiene la garantía legal: si el artista
   no indica otra, es de un año desde la entrega. Escríbenos a narinocultura@gmail.com y lo resolvemos con el
   artista».
3. **§8 Reembolsos: di solo lo que la parte F hace de verdad.** Si un pago por PSE o Nequi no se puede devolver por
   Wompi y la administración transfiere a una cuenta que da el comprador, el texto tiene que decir eso:
   «te devolvemos el dinero por el mismo medio cuando se pueda, o por transferencia a la cuenta que nos indiques, y te
   enviamos la referencia».
4. **§5: la entrega automática no quita el plazo para reclamar.** Agrega una línea: «Si la damos por entregada y no te
   llegó, usa «Tengo un problema» → «No ha llegado» dentro de los 5 días hábiles siguientes».
5. **§2 y §11: los datos del artista para un reclamo.** El art. 53 pide que un portal donde otros venden guarde la
   identificación de cada vendedor (nombre, documento, dirección y teléfono) y se la dé al comprador que quiere
   reclamar. Revisa qué guarda hoy la plataforma: «Datos de pago» y la cuenta tienen nombre, documento y teléfono; la
   dirección física quizá no esté. No agregues campos nuevos en este PR sin decírmelo. En el texto:
   - §2: «guardamos la identificación de cada artista y te la damos si necesitas presentar una queja»;
   - §11: «para una devolución por retracto le damos al comprador la dirección que nos indiques».

### Tus tres puntos
1. **La comisión: con el porcentaje vigente.** Para el artista, la comisión es una condición del contrato: «puede
   descontarle una comisión» sin decir cuánto no le sirve.
   - La página lee el porcentaje del backend y dice «Hoy la comisión es de X % del precio de la obra; el envío no
     paga comisión».
   - Si cambia, se avisa a los artistas antes y aplica solo a las ventas posteriores. Escríbelo así en §2 y en §11.
2. **La garantía:** la de un año, como en la corrección 2.
3. **La aceptación: dos casillas, no una.** La autorización de datos de la Ley 1581 tiene que ser expresa, así que va
   aparte de los términos:
   - «Autorizo el tratamiento de mis datos según la Política de privacidad», como hoy;
   - «Acepto los Términos y condiciones».

   Guarda la versión y la fecha de cada una.

   **Las cuentas existentes:** no basta con aceptar en la primera compra, porque un artista no compra y §11 es sobre
   todo para él. Además, la privacidad 1.7 trae datos nuevos. Hazlo así:
   - Al iniciar sesión, en la web y en la app, si la cuenta no tiene las versiones vigentes, aparece una pantalla
     única «Actualizamos los términos y la política», con los dos enlaces y las dos casillas.
   - «Ahora no» deja seguir navegando.
   - El backend exige las versiones vigentes, con un 400 y un código propio, para comprar (checkout y entrega),
     pujar, publicar una obra, abrir una subasta y marcar un envío. Los clientes llevan a la pantalla de aceptación
     cuando reciben ese código.

### La privacidad 1.7: agrega dos cosas
- **Reclamos (parte F):** guardamos el motivo, lo que cuentas y las fotos que adjuntas. Los ven tú, el artista de esa
  venta y la administración. Se conservan con la orden.
- **Devoluciones:** en un retracto, el comprador recibe la dirección que el artista indique para devolver la obra.

Lo demás de la 1.7 está bien. Con esto, ajusta el texto y sigue. La pantalla de aceptación y la exigencia en el
backend van en los dos clientes, cada una con sus pruebas.
