# Registro de cambios

Versiones de Nariño Cultura con [versionado semántico](https://semver.org/lang/es/). Cada versión es una etiqueta
`vX.Y.Z` sobre `main`, la rama que está en producción. El flujo de trabajo está en [docs/FLUJO_GIT.md](docs/FLUJO_GIT.md).

## [Sin publicar]

## [1.17.1] — 2026-12-07

Corrección del backend, la web y la app. Sin migraciones.

### Correcciones

- **«Ver público» del músico abre su perfil musical (app).** En Mi perfil, quien hace música y tiene perfil musical
  veía su perfil de artista, solo con obras de arte; ahora ve su perfil de músico.

- **Las fotos de las tarjetas se ven completas (web y app).** Las obras del catálogo, la tienda, las subastas, los
  perfiles y favoritos, los afiches del calendario de eventos y las fotos del portafolio ya no se recortan: la foto
  va entera sobre una copia suya difuminada que llena el recuadro. En la app, igual en la galería del detalle de la
  obra y en las tarjetas de las subastas.

### Novedades

- **Perfil híbrido (backend, web y app).** Cuando la misma persona tiene perfil de artista y de músico, su perfil de
  artista muestra debajo sus obras musicales y el de músico sus obras de arte; si no tiene obras de un tipo, esa
  sección no aparece. El API trae `musician_slug` en los artistas y `artist_profile_id` y `artist_profile_slug` en los
  músicos. En la web, los paneles de artista y de músico enlazan a «Ver mi perfil público».
- **Carrusel de afiches en el inicio (web y app).** Los afiches de los eventos que no han terminado pasan solos cada
  6 s y cada uno lleva a su evento; se detienen con el puntero o el foco y no se mueven solos si se pidió menos
  movimiento. En la web reemplaza la imagen fija del Carnaval, que queda mientras cargan o si no hay afiches; en la app,
  sin afiches queda la obra destacada.

## [1.17.0] — 2026-12-07

Versión menor de la web, la app y el backend, con el pulido para la entrega. **Dos migraciones**:
`administration.0001_registro_de_auditoria` y `payments.0005_cobros_por_reembolsar`.

### Novedades

- **Registro de auditoría de la administración (HU-07, HU-31, HU-42).** Queda quién hizo qué, sobre qué y qué cambió
  (antes y después): cuentas (crear, rol, estado, borrar, habilitar pujas), moderación de obras, subastas y eventos,
  reclamos, devoluciones de cobros y pagos a artistas. Se escribe en la misma transacción que la acción.
  `GET /api/v1/admin/audit-log/` y la página «Registro de auditoría» del panel web.
- **Puja mínima del 5 % (HU-27).** Cada puja sube al menos `AUCTION_MIN_INCREMENT_PCT` (5 por defecto) sobre el precio
  actual, redondeado al peso; la web y la app muestran la puja mínima y el rechazo dice el monto.
- **Una subasta dura entre 1 y 30 días (HU-26)**, también por la API.
- **Filtros de «Mis pedidos» y «Mis compras» por estado y fechas (HU-24)**, en la web y en la app; la app trae hasta
  100 pedidos, como la web.
- **Aviso a los inscritos si un evento cambia o se cancela (RF24).** Si cambian la fecha, la hora o el lugar, llega
  «Tu evento cambió» (y el recordatorio se vuelve a programar); si se borra, «Se canceló un evento». Bandeja, push y
  correo.
- **Cobros por devolver.** Un pago que Wompi aprueba cuando el pedido ya no está por pagar, o que repite un cobro,
  queda «por reembolsar» con su motivo y avisa al comprador y a la administración; en Transacciones se filtra «Por
  devolver» y se registra el reembolso.

### Correcciones

- **La descripción sugerida con IA ya no reemplaza la del artista.** En público solo se ve la del artista; la sugerida
  le aparece a él, marcada «Sugerida con IA · solo tú la ves», con «Usar esta descripción» o «Descartar».
- **Una transacción solo avanza:** un rechazo tardío no deshace un pago aprobado ni un aprobado tardío un reembolso.
- **La cifra de obras pendientes** del panel ya no cuenta las reservadas en una orden por pagar.
- **App:** los selectores de fecha y demás textos de Material salen en español; cada día del calendario mide 48 × 48
  también en un teléfono de 360 (RNF09).
- **Seguridad:** dependencias del backend (Django 5.2 LTS) y de la web sin vulnerabilidades conocidas.

### Calidad e integración continua

- Cobertura exigida al 100 % en la web y en la app (el backend ya la exigía), `npm audit`, `pip-audit` y Dependabot.
- Nuevo job «Concurrencia (Postgres y Redis)»: pujas y compras al mismo tiempo sobre PostgreSQL 16, una tarea por el
  broker de Redis que corre un worker de Celery, y una puja por la capa de canales.
- e2e en cada push a `main` y cada noche en Chromium, Firefox y WebKit; la accesibilidad de Lighthouse bloquea y el
  rendimiento avisa por debajo de 0,8.

## [1.16.0] — 2026-12-07

Versión menor de la web, la app y el backend. Sin migraciones.

### Novedades

- **Obras musicales en el catálogo (web y app).** El catálogo tiene dos pestañas, «Obras de arte» y «Obras musicales».
  Las musicales salen en orden de llegada, de la más reciente a la más antigua, con quién la hizo (lleva a su perfil),
  cuándo llegó y sus enlaces para escucharla; se buscan por título o por músico. En la web la pestaña queda en el
  enlace (`?tipo=musica`). El backend suma `GET /api/v1/musicians/works/catalog/`, público y paginado, solo con
  músicos activos.
- **«Añadir obra» pregunta qué se va a añadir (web y app).** El botón del catálogo ofrece «Obra de arte» u «Obra
  musical»; quien aún no tiene perfil de músico y elige la musical va primero a crearlo.

### Correcciones

- **En la web las subastas no mostraban qué se subastaba.** La lista y la sala ahora muestran la foto de la obra, su
  título y su artista, y la sala enlaza a la obra (PR #641). La app ya lo mostraba.
- **Dos pruebas de la web fallaban a veces según lo que tardaba la suite.** Ahora esperan a que carguen los módulos
  diferidos en lugar de depender del tiempo, sin subir los tiempos de espera.

## [1.15.6] — 2026-12-06

Hotfix de la web, la app y el backend durante la prueba piloto. Sin migraciones.

### Novedades

- **«Tarea finalizada, siguiente» en la franja del piloto (web y app).** Por si la comprobación automática no se ve, el
  participante la pide con el botón: la plataforma revisa en ese momento lo que hizo su cuenta. Si cumplió el criterio,
  la tarea termina y sigue la próxima; si no, le dice qué falta y le deja seguir intentando o pasar a la siguiente (queda
  N). El motivo queda en el detalle de la tarea, para el observador.

### Correcciones

- **En la web el reloj de la tarea no paraba al terminarla.** En un computador compartido, la prueba quedaba a nombre de
  la cuenta que seguía abierta de la persona anterior; al entrar con su propia cuenta, la web no la volvía a enlazar y el
  backend lo habría rechazado, así que la plataforma revisaba la cuenta equivocada y la tarea nunca se daba por
  terminada. Ahora cada inicio de sesión enlaza la prueba (web y app), el backend la pasa a la cuenta nueva mientras no
  haya una tarea detectada, y si el enlace falla sin conexión se reintenta.
- **«Este enlace de la prueba ya se usó o venció» a quien ya estaba dentro.** Si el participante vuelve a abrir el
  enlace de WhatsApp, la web y la app siguen en su prueba en lugar de mostrar el error (PR #637).

## [1.15.5] — 2026-12-06

Hotfix de la app. Sin migraciones.

### Correcciones

- **La obra destacada del inicio recortaba la foto.** Una obra vertical perdía la parte de arriba y la de abajo, y el
  fondo de la foto se veía como un recuadro gris bajo el título. Ahora la tarjeta es cuadrada, la foto se ve completa
  sobre la misma foto desenfocada y el título queda debajo, sin taparla.

## [1.15.4] — 2026-12-06

Correcciones para la prueba piloto en el backend, la web y la app. Sin migraciones.

### Correcciones

- **Verificación del correo.** El correo sale en segundo plano y se reintenta, así que el registro ya no muestra un
  error si el envío falla. Abrir de nuevo un enlace ya usado (o que el antivirus del correo abrió antes) dice que la
  cuenta ya estaba verificada. En el celular, el enlace abre la app, verifica la cuenta y lleva a iniciar sesión.
- **Nombre del creador.** Al cambiar el nombre de la cuenta, el perfil del creador y sus obras muestran el nombre
  nuevo en la web y en la app.
- **Prueba piloto.** La consola tiene «Crear una subasta de prueba», que abre una subasta de siete días con una obra
  de prueba libre y la deja elegida para la tarea de las subastas.
- **Inicio de sesión de la web.** Las páginas de la cuenta se ven como en la app, y todos los campos de contraseña
  tienen el botón para verla u ocultarla.
- **Pestañas de la app.** Cambian con un fundido corto y no vuelven a cargar todo cada vez. El inicio ya no repite
  «Ver catálogo» y «Ver eventos», que están en la barra de navegación.
- **Calendario de eventos.** En la web y en la app, los días tienen un tamaño proporcionado, los números se leen mejor
  y el día de hoy queda marcado.

## [1.15.3] — 2026-12-05

Hotfix de la web y de la app. Sin migraciones.

### Correcciones

- **Las tarjetas recortaban la foto de la obra.** Ahora la foto se ve completa, y el espacio que sobra queda con el
  fondo suave de la tarjeta. En la web: el catálogo, las recomendaciones, la tienda, el perfil del artista y «Mis
  obras». En la app: el catálogo, las destacadas del inicio, los favoritos, «Mis obras» y las subastas.

## [1.15.2] — 2026-12-05

Correcciones de la web y de la app, y un APK con las notificaciones push encendidas. Sin migraciones.

### Correcciones

- **Las obras no decían de quién eran.** En la web, la tarjeta del catálogo y el detalle no mostraban al artista; ahora
  dicen «de …» y el detalle enlaza a su perfil. En la app salía el nombre armado con el enlace del perfil
  («Hypertitanfuzz») en vez del nombre artístico («Artesanias Jaramillo»). El carrito del invitado guardaba ese mismo
  enlace como nombre (PR #626).
- **«Descarga la app» se veía rara:** el título quedaba pegado a la barra y las tarjetas y el botón se estiraban.
- **El APK de la 1.15.0 no recibía notificaciones push:** se compiló sin la configuración de Firebase. El APK de esta
  versión la lleva, y un APK firmado ya no se puede compilar sin ella.
- **Pruebas del backend en Windows y monitor de disponibilidad continuo** (PR #625).

## [1.15.1] — 2026-12-05

Hotfix del backend: las notificaciones push no llegaban al celular. Sin migraciones.

### Correcciones

- **Ningún push llegaba al celular.** La tarea `send_push` agregaba el id del aviso (un UUID) a los datos del mensaje y
  el envío fallaba al pasarlo a JSON (`TypeError: Object of type UUID is not JSON serializable`), antes de llamar a
  Firebase. Se vio al correr `avisar_terminos_nuevos`: los 9 correos y los avisos de la bandeja llegaron, los 9 push
  no. Ahora el id va como texto, y el servicio convierte a texto lo que JSON no conoce (UUID, decimales, fechas) para
  que un valor así no vuelva a tumbar el aviso entero. Los push perdidos no se reenvían: esos avisos siguen en la
  bandeja.

## [1.15.0] — 2026-12-04

La compra trae su entrega: el artista define a dónde envía y si deja recoger, el comprador elige la dirección y la
forma de entrega, y el pago al artista se libera cuando pasa el plazo para reclamar sin reclamos. La cuenta acepta los
Términos y condiciones 1.0 y la política de privacidad 1.7, y no se puede eliminar con algo por cerrar.

### Nuevo
- **La compra trae su entrega (V-0037, RF45), en el backend.** Antes la plataforma cobraba sin pedir dirección ni forma
  de entrega.
  - **«Envíos» del artista** (`GET/PUT /artists/me/shipping/`):
    - el municipio de origen;
    - la tarifa en COP para su municipio, el resto del departamento y el resto de Colombia. Vacía, no envía a esa zona;
      0, envío gratis;
    - si deja recoger en persona, con el punto y el horario;
    - el plazo de despacho, de 1 a 10 días hábiles.
  - **«Mis direcciones»** del comprador (`/shipping/addresses/`): quién recibe y su teléfono, el municipio, la
    dirección, el barrio y las indicaciones. Siempre hay una predeterminada.
  - **Departamentos y municipios del DANE** (`GET /shipping/divipola/`, pública), con su fuente y licencia en
    [docs/DIVIPOLA.md](docs/DIVIPOLA.md) y el comando `actualizar_divipola`.
  - **Cotización del carrito por artista** (`POST /marketplace/quote/`): qué formas de entrega ofrece cada uno para la
    dirección elegida, cuánto cuestan y, si una no está, por qué. El servidor calcula la zona y el costo.
  - **El checkout pide la entrega de cada artista y el total que vio el comprador.** El total ya incluye el envío y es
    el que va a Wompi. Si cambió desde la cotización, responde 409 con el total nuevo.
  - **Un envío por orden y artista**, con una copia de la dirección o del punto de entrega que no cambia después. Al
    pagarse la orden corre el plazo de despacho (días hábiles, sin festivos de Colombia) y se genera el código de 6
    caracteres para recoger en persona. El comprador lo ve en su orden, con el punto de entrega del artista, que solo
    aparece con la orden pagada. El artista ve en «Mis ventas» a quién y a dónde enviar, sin ese código.
  - **La subasta ganada elige su entrega antes de pagar** (`POST /marketplace/orders/{id}/quote/` y
    `PUT /marketplace/orders/{id}/delivery/`): la puja ganadora más el envío, dentro del mismo plazo de 48 horas. Una
    compra directa hecha antes de la 1.15.0 y todavía por pagar elige su entrega por las mismas rutas.
  - **La entrega no cambia durante 30 minutos después de abrir el pago**, ni con un pago en curso en Wompi: la ventana
    de pago abierta cobraría el total anterior.
  - **Un pago que Wompi aprueba por otro monto no se pierde:** queda registrado con su monto real y el estado «Monto
    distinto: por reembolsar», la orden sigue por pagar y la administración y el comprador reciben el aviso. Antes solo
    quedaba en el registro del servidor.
  - **La obra guarda alto, ancho, profundidad, peso y si es frágil.** Son opcionales y `dimensions` se arma con ellos.
- **El envío después del pago (V-0037, RF45),** en el backend (`/shipping/shipments/{id}/…`):
  - el artista lo **despacha** con la transportadora y el número de guía (`ship/`), con el enlace de rastreo y la foto
    del comprobante opcionales; o lo deja **listo para recoger** (`ready/`) y entrega escribiendo el código del
    comprador (`deliver/`, con un máximo de 10 intentos por minuto);
  - el comprador confirma **«Recibí mi obra»** (`received/`);
  - solo se dan los pasos válidos, solo quien puede darlos y solo con la orden pagada;
  - **avisos** en la bandeja, con push, y por correo en cada paso, a quien corresponde;
  - **Celery Beat:** recuerda el plazo de despacho al artista un día hábil antes y el mismo día; a los 2 días hábiles
    de atraso avisa al comprador y a la administración; recuerda confirmar al comprador al día 5 de enviado y da la
    entrega por hecha al día 7.
  - Cerrada la venta (entregada y pasado el plazo del retracto, o cancelada), el artista deja de ver el teléfono y la
    dirección de quien recibió; le quedan el nombre y el municipio (Ley 1581).
- **El pago al artista se libera con la entrega (V-0037, RF47).** La liquidación nace **retenida**. Cuando la obra se
  entrega, se fija su fecha de liberación (`release_at`): el día siguiente al 5.º día hábil después de la entrega,
  con los festivos de Colombia, que es el último día para reclamar. Si para entonces no hay reclamo, queda **«Por
  pagar»** y el artista recibe el aviso. El envío que pagó el comprador se
  suma completo al neto del artista, sin comisión (`shipping_amount`).
- **«Tengo un problema» (V-0037, RF46), en el backend,** como lo dicen los Términos:
  - **el comprador reporta un problema** (`POST /shipping/shipments/{id}/claim/`) con el motivo, qué pasó y hasta 5
    fotos. Antes del despacho solo puede pedir cancelar; en camino o listo para recoger, que no ha llegado; entregado,
    hasta el 5.º día hábil, que no llegó, llegó dañada, no corresponde a la descripción o que quiere devolverla
    (retracto, sin dar razones). El envío queda «En reclamo», no avanza y el pago al artista sigue retenido. El pedido
    trae el último reclamo y los motivos que se pueden elegir hoy (`claim`, `claim_reasons`);
  - **pedir cancelar** no lleva fotos («Para cancelar no hacen falta fotos.»). Lo acepta el artista en «Mis ventas»
    (`accept-cancel/`), o se acepta solo si ya pasó su plazo de despacho; la obra vuelve a estar disponible. Si la
    administración la rechaza, el artista tiene para despachar los días hábiles que le faltaban al pedirla, desde ese
    día: no queda atrasado por el tiempo que estuvo congelado;
  - **el artista cuenta su versión** (`artist-response/`) en un reclamo abierto que no sea una cancelación: texto,
    hasta 3 fotos o los dos (la guía de entrega, cómo la empacó). La ven él y la administración, que recibe el aviso
    en la bandeja; el comprador no. Cambiarla reemplaza el texto; las fotos anteriores se quedan si no manda nuevas;
  - **el retracto** le da al comprador la dirección de devolución de «Envíos» del artista (`return_address`; sin ella,
    la del punto de entrega; sin ninguna, el artista la escribe en el reclamo). Cuando el artista marca «Recibí la
    devolución», la obra vuelve a estar disponible y falta el reembolso. A los 20 días sin devolución la
    administración recibe el aviso, con la fecha límite de los 30 días para reembolsar;
  - **el panel «Reclamos»** (`/admin/claims/`) decide a favor del comprador o del artista, siempre con la razón, que
    les llega a los dos. A favor del artista, el envío vuelve a como estaba y el plazo del pago sigue con los días
    hábiles que le faltaban. A favor del comprador, la liquidación del artista se anula y se reembolsa por Wompi, con
    su referencia, o por transferencia: se le pide al comprador la cuenta, la escribe en su pedido y, hecha la
    transferencia, quedan solo los últimos 4 dígitos;
  - **la orden pasa a «Reembolsada»** cuando todos sus envíos se cancelaron y ya no queda ningún reembolso por hacer;
  - cada paso avisa por correo y en la bandeja a quien corresponde.
- **«Tengo un problema» en la web (V-0037, RF46).**
  - **El comprador,** en su pedido: «Tengo un problema» con los motivos que aplican ese día, qué pasó y hasta 5 fotos
    (antes del despacho, solo pedir cancelar). Ve su reclamo, en qué va, la razón de la decisión y, si se la piden, el
    formulario de la cuenta para el reembolso, con las mismas reglas de los datos de pago.
  - **El artista,** en «Mis ventas»: lo que reportó el comprador, «Aceptar la cancelación», la dirección de devolución
    si no la tenía, «Recibí la devolución» y su versión para la administración, con hasta 3 fotos. En «Envíos», la
    dirección de devolución (opcional).
  - **El panel «Reclamos»** (`/admin/claims`): por estado, con lo que dice cada parte, el envío, los días que quedan en
    un retracto, la decisión con su razón, pedir la cuenta y registrar el reembolso.
  - Cada envío se manda una sola vez aunque se toque dos veces el botón.
- **«Tengo un problema» en la app (V-0037, RF46),** con los mismos textos y reglas de la web:
  - **el comprador,** en su pedido: «Tengo un problema» con los motivos que aplican ese día, qué pasó y hasta 5 fotos
    (pedir cancelar no lleva ni texto ni fotos); su reclamo, en qué va y la cuenta para el reembolso si se la piden.
    Con un reclamo, el pedido no muestra la insignia del envío y sigue diciendo cuándo se entregó;
  - **el artista,** en «Mis ventas»: «Aceptar la cancelación», la dirección de devolución, «Recibí la devolución» y
    su versión con hasta 3 fotos (las nuevas reemplazan a las anteriores). En «Envíos», la dirección de devolución;
  - una venta en reclamo sigue en «Pedidos por entregar». El panel «Reclamos» está solo en la web.

- **Para vender hay que tener datos de pago y envíos (V-0037).** Sin ellos no se crea una obra
  (`POST /artworks/`) ni se abre una subasta: la respuesta (400) dice qué falta en `missing` (`payout_account`,
  `shipping`) para que la web y la app lleven a completarlo. Por la misma razón, el administrador no puede publicar
  la obra (409, con lo que le falta al artista). Los artistas que ya tenían obras a la venta sin esos datos reciben
  un aviso en la bandeja, y el administrador los ve en `GET /admin/sellers/missing-data/`. Las obras de prueba del
  piloto no generan liquidaciones ni se envían: no piden datos de pago ni envíos (al publicarlas, al abrir su
  subasta, en la lista del administrador ni en el aviso).
  Una obra creada dentro de una sesión activa del piloto (la T3) no pide nada y nace como obra de prueba: no llega
  al catálogo real ni a las cifras.
- **La compra de prueba del piloto se recoge en un punto de prueba (V-0037, I).** Si todas las obras de un artista
  en la compra son de prueba, la entrega ofrece solo «Recoger en persona», gratis y lista al día hábil siguiente, en
  «Punto de prueba del piloto (no es una dirección real)»; «Envío por transportadora» dice «Las obras de prueba del
  piloto se recogen en persona.». Así la T5 no pide una dirección real y marcar la obra como de prueba basta para
  comprarla, aunque el artista no tenga «Envíos». Una compra de prueba no recuerda el despacho, no avisa atrasos ni
  pedidos sin recoger y no se da por entregada sola. La franja de la T5 suma «Entrega: Recoger en persona (es de
  prueba: no se entrega nada)», y la T5 se sigue cumpliendo al quedar pagada la orden. Si todo el carrito es de
  prueba, la web y la app no muestran «¿A dónde te la enviamos?»: la cotización trae `pilot_test` por artista. Un
  e2e nuevo (`piloto-compra.spec.ts`, con `manage.py e2e_compra_de_prueba`) hace la compra de la T5 con una cuenta sin
  direcciones y mide el paso de entrega: se puede pagar sin tocar nada.
  Como un envío de prueba queda «Por despachar» para siempre, no cuenta como pendiente al eliminar la cuenta (ni para
  el comprador ni para el artista), no admite reclamos («Las compras de prueba del piloto no tienen reclamos.») y el
  pedido (`is_pilot_test`) solo dice «Obra de prueba del piloto: no se entrega nada.», sin plazo, código, «Recibí mi
  obra» ni «Tengo un problema»; el checkout dice lo mismo en vez del plazo. «Mis ventas» ya no mostraba las órdenes de
  prueba (V-0036).
- **El correo «Completa tus datos para vender»** (`manage.py avisar_datos_para_vender`): el mismo aviso de la bandeja,
  por correo, a cada artista con obras a la venta al que le falta algo. Llega una sola vez aunque el comando se corra
  de nuevo; si el correo falló, la siguiente corrida lo reintenta. **Después de desplegar la 1.15.0:** correrlo primero con `--dry-run`, que dice a cuántos les llegaría sin
  enviar nada, y después sin él.
- **Un pedido para recoger que nadie recoge** no se da por entregado (sin el código no hay prueba) y el pago del
  artista sigue retenido. A los 5 días hábiles de quedar listo, Celery Beat le recuerda al comprador dónde recogerlo;
  a los 10, avisa a la administración, y al comprador que ya la avisó, para resolverlo.
- **La entrega en la web (V-0037).**
  - **Checkout:** la dirección de envío (de «Mis direcciones»), cómo recibir las obras de cada artista (envío por
    transportadora o recoger en persona, con su costo o por qué no está) y el resumen Obras / Envío / Total. Si solo
    hay una forma, queda elegida. Si el total cambió, lo dice y vuelve a cotizar.
  - **«Mis direcciones»** en «Mi perfil» del comprador, del artista y de la gestora: agregar, editar, borrar y hacer
    principal, con el departamento y el municipio del DANE.
  - **«Envíos»** en el perfil del artista (también en el menú de su foto): origen, tarifas por zona, recoger en
    persona y plazo de despacho.
  - **Medidas de la obra** al crearla y editarla: alto, ancho, profundidad, peso y si es frágil.
  - **«Pedidos por entregar»** en «Mis ventas»: a quién y a dónde, el plazo, «Marcar como enviada» con la guía,
    «Marcar como «Lista para recoger»» y «Confirmar entrega» con el código del comprador.
  - **La orden del comprador** muestra su entrega: el estado, la dirección o el punto de entrega, el plazo, el código
    para recoger, la guía y «Recibí mi obra». Una subasta ganada, o una compra de antes de la 1.15.0, elige allí su
    entrega antes de pagar.
  - **«Completa tus datos para vender»** al crear una obra o abrir una subasta sin datos de pago o envíos, con el
    enlace a lo que falta; el administrador ve en «Obras» a los artistas con obras a la venta a los que les faltan.
  - **«Pagos a artistas» y «Mis pagos»** muestran las retenidas, lo que se suma del envío y por qué se retiene.
- **La entrega al comprar, en la app (V-0037).**
  - **«Entrega»**, entre el carrito y el pago: la dirección (de «Mis direcciones», o una nueva sin salir de ahí), cómo
    recibir lo de cada artista, con su costo o por qué no está, y el resumen Obras / Envío / Total. Si solo hay una
    forma, queda elegida. Si el total cambió, lo dice y vuelve a cotizar.
  - **«Mis direcciones»** en «Compras y actividad» del perfil: agregar, editar, borrar y hacer principal, con el
    departamento y el municipio del DANE.
  - **La orden** muestra la entrega de cada artista: el estado, la dirección o el punto de entrega, el plazo, el código
    para recoger, la guía con su seguimiento y «Recibí mi obra». Una subasta ganada, o una compra de antes de la
    1.15.0, elige su entrega en el pago, que no se habilita sin ella. Si ya la tiene, al cambiarla aparece marcada.
- **Lo del artista, en la app (V-0037).**
  - **«Envíos»** en el perfil: desde dónde despacha, quién lleva la obra, cuánto cobra en su municipio, en su
    departamento y en el resto del país (o que ahí no envía), si se puede recoger, dónde y cuándo, y en cuántos días
    despacha.
  - **«Pedidos por entregar»** en «Mis ventas», el más antiguo primero: a quién y a dónde, el plazo, «Marcar como
    enviada» (transportadora, guía, seguimiento y una foto opcional), «Lista para recoger» y el código de entrega.
  - **Medidas para el envío** al publicar o editar una obra: alto, ancho, fondo, peso y si es frágil.
  - **«Completa tus datos para vender»** al publicar una obra o abrir una subasta sin datos de pago o envíos, con el
    enlace a lo que falta. Dos toques seguidos publican la obra o abren la subasta una sola vez.
  - **«Mis pagos»** muestra lo retenido, lo que se suma del envío y por qué se retiene. Los avisos de
    la entrega llevan a la venta, a la orden o a «Mis pagos».
- **El glosario de la app** trae la tabla «Envío» y los estados «Retenida» y «Por pagar» de la liquidación, para
  que coincida con `docs/GLOSARIO.md`.
- **Pruebas e2e:** la compra elige su entrega; la liquidación pasa por retenida, «Lista para recoger», el código de
  entrega y «Por pagar» (`manage.py e2e_vence_la_retencion`); el pago de subastas elige su entrega antes de pagar.
  `seed_demo` deja a la artista lista para vender y al comprador con una dirección en Pasto.
- **Términos y condiciones 1.0 y Política de privacidad 1.7 (V-0037),** en la web (`/terminos`) y en la app, con el
  mismo texto; se leen con o sin sesión. La comisión que dicen es la que usa el cobro a los artistas
  (`GET /legal/`, pública). Con una comisión de 0 dicen «Hoy no cobramos comisión: el artista recibe el precio
  completo de la obra y lo que cobra de envío…», en vez de un 0 % que se descuenta.
  - **El registro pide dos casillas aparte:** la autorización de datos y los Términos. La cuenta guarda la versión de
    cada uno y la fecha; la orden, la versión de los Términos con la que se pagó.
  - **Con una versión anterior, la cuenta navega pero no compra, puja, publica obras, abre subastas ni da un paso del
    envío como artista:** la API responde 400 (`code: legal_pending`) y la web y la app abren «Actualizamos los
    términos y la política» (`POST /users/me/legal/`). Nunca se frena «Recibí mi obra», ver o cambiar la cuenta,
    cerrar sesión, eliminarla ni aceptar. «Ahora no» deja seguir navegando hasta la próxima acción que lo necesite.
  - **La privacidad 1.7** suma los datos de entrega, los envíos, los reclamos y las devoluciones, las transportadoras,
    y que a quien presenta una queja solo se le da la identificación del artista que exige la ley.
  - **La web y la app no repiten el texto para las apps anteriores:** con `legal_pending`, la pantalla que hizo la
    acción dice «Acepta los términos y la política para continuar.»
  - **Suspender una cuenta pide la razón** (`suspension_reason`) en el panel de la web, y la persona la recibe por
    correo con a dónde escribir, como prometen los Términos. Ya no puede entrar, así que no va a la bandeja.
  - **`manage.py avisar_terminos_nuevos`,** para correrlo una vez en el despliegue de la 1.15.0: avisa del cambio por
    correo y en la bandeja a cada cuenta activa que no tiene aceptadas las versiones vigentes (Decreto 1377 de 2013,
    art. 5). Quien ya lo recibió no lo vuelve a recibir; un correo fallido se reintenta sin repetir el aviso de la
    bandeja. `--dry-run` dice a cuántos les llegaría.

### Cambia
- **«Pagos a artistas» no deja pagar una liquidación retenida.** «Mis pagos» dice por qué está retenida y cuándo se
  libera (`hold_reason`), y los totales traen lo retenido (`held_total`). El estado `PENDIENTE` se llama ahora «Por
  pagar»; las liquidaciones de antes siguen como estaban.
- **No se paga una orden sin su entrega:** «Elige cómo recibir tu obra antes de pagar.»
- **«Mis direcciones» guarda hasta 10.**
- **Las fotos de un reclamo y el comprobante de la guía se borran del almacenamiento** cuando su fila desaparece (las
  fotos de la versión del artista que se reemplazan, un reclamo o un envío que se borra).
- **Una app 1.14.x no puede hacer el checkout:** recibe «Elige cómo recibir tus obras antes de pagar. Si usas la app,
  actualízala.»
- **Una app anterior a la 1.15.0 que intenta comprar o vender sin las versiones vigentes aceptadas** recibe «Actualizamos
  los Términos y condiciones y la Política de privacidad. Acéptalos para continuar: si no ves cómo, entra en la web o
  actualiza la app.»
- **Los pull requests a `feature/logistica` corren la CI** (backend, web, e2e y app), como los de `develop`.
- **La cuenta no se elimina con algo por cerrar (V-0037).** Antes de borrar nada, la eliminación responde 409
  (`code: pending_items`) con la lista de lo que falta, en frases para la persona, y la web y la app la muestran
  completa:
  - ventas por entregar;
  - compras sin entregar;
  - pagos en curso en Wompi, de una compra suya o de una obra suya;
  - reclamos abiertos;
  - reembolsos por recibir;
  - subastas propias activas o que esperan el pago;
  - subastas de otros que va ganando;
  - subastas ganadas u ofertas por pagar.

  La app ya no revisa por su cuenta las subastas activas: lo dice el backend, igual que en la web.

### Correcciones
- **Si al ganador de una subasta le rechazan el pago, la orden con la que reintenta conserva la entrega que eligió** y
  cobra la puja más ese envío (#511). Antes copiaba el total con el envío como precio de la obra y quedaba sin
  entrega.

## [1.14.1] — 2026-12-04

La prueba piloto ya no depende de que alguien le dicte datos al participante: cada tarea trae los suyos en la franja,
y la compra y la puja usan obras de prueba que no tocan los datos reales (V-0036).

**Es versión de parche**, como se pidió en V-0036: la API solo agrega campos y dos rutas del administrador, sin romper
nada. **Tiene tres migraciones** que solo agregan columnas: `artworks.0005`, `marketplace.0009` y `pilot.0003`.

### Nuevo

- **«Datos para esta tarea» en la franja del piloto (V-0036).** Debajo de la instrucción, en la web y en la app, antes de empezar y con la tarea en curso:
  - **T3:** usar una foto de la galería (app) o del computador (web), con dos imágenes de ejemplo para descargar.
  - **T4:** el género y la ciudad que busca.
  - **T5:** la obra que compra, con «Ver la obra», y el recuadro «Pago de prueba: no se cobra dinero real» con la tarjeta del sandbox de Wompi, qué hacer si Wompi pide otros datos y qué pasa al volver.
  - **T6:** la subasta y «Puja más que la oferta actual».
  - **T7:** un afiche de ejemplo para descargar.
  - Las instrucciones ya no dicen «que le indico» ni «que le entregaron»: nombran el objetivo y remiten a los datos. La T5 pasa a «Compre la obra de los datos de abajo», así que mide el carrito y el pago, no la elección de la obra.
  - El material de ejemplo es inventado y se sirve en `/material-piloto/` de la web (no en `/piloto/`, que abre la app). Se genera con `docs/piloto/generar_material.py`.
- **La consola elige los datos de cada sesión.** «Nueva sesión» propone el género y la ciudad con más músicos activos, la primera obra de prueba y la subasta de prueba que dura más; se pueden cambiar. La obra de la T5 es obligatoria para quien compra. En la sesión, «Avisos de la sesión» dice si su obra o su subasta dejaron de servir.
- **Obras de prueba del piloto.** El administrador marca una obra en «Obras» → «Todas las obras» → «Marcar como obra de prueba». Una obra de prueba:
  - no sale en el catálogo, el perfil del artista, «Recomendado para ti», las populares, las respuestas del asistente ni los favoritos de quien no está en el piloto, y no avisa a los seguidores;
  - no cuenta en las métricas del panel ni en las estadísticas del artista (ventas, vistas, número de obras);
  - solo se compra o se puja dentro de una sesión del piloto, y quien está en una sesión solo compra o puja en ellas («En la prueba piloto, compra la obra de los datos de la tarea»);
  - al venderse no genera liquidación ni el aviso «vendiste una obra»;
  - vuelve a estar a la venta al crear una sesión con ella.
  - El detalle de la obra, en la web y en la app, lo dice con «Obra de prueba del piloto».
- **Contrato de la API (solo agrega):**
  - `GET /api/v1/admin/pilot/options/`: valores por defecto y listas para la consola.
  - `PATCH /api/v1/admin/artworks/<id>/pilot-test/` con `{"is_pilot_test": true|false}`; 409 si una orden por pagar reserva la obra o su subasta tiene pujas.
  - Las obras traen `is_pilot_test` (solo lectura).
  - Cada tarea del estado del piloto trae `data` (`items`, `notes`, `payment`, `links`, `page`), y la sesión del administrador trae `genre`, `city`, `artwork`, `auction` y `warnings`. Crear una sesión acepta `genre`, `city`, `artwork` y `auction`.

### Cambia

- **En el piloto, Wompi se abre en otra pestaña de la web**, para que la franja siga a la vista. Si el navegador la bloquea, se abre en la misma. Fuera del piloto no cambia nada, y en la app Wompi sigue abriéndose en el navegador.
- **La franja del piloto llega hasta media pantalla** y lo demás se desplaza, en la web y en la app: con los datos de la T5 crece.
- **La pestaña «Artistas» de la barra pasa a «Creadores»**, en la web y en la app: reúne Artistas | Músicos, que siguen como pestañas internas. Solo cambia el texto; las rutas y los enlaces son los mismos.

### Correcciones

- **La web confirma el pago al volver de Wompi, como la app.** Volvía a `/payment/pending` sin la orden y se quedaba en «Pago en proceso» aunque el pago se aprobara. Ahora vuelve a `/payment/return/<orden>`, consulta la orden cada 5 segundos hasta 10 minutos y lleva a «¡Pago confirmado!» o a «Pago rechazado». No usa `/payment/pending/<orden>` porque esa la reclama la app, y en un celular con la app el pago de la web terminaría en ella.
- **«¡Pago confirmado!» en la web**, igual que en la app y en el aviso; decía «¡Pago exitoso!».

## [1.14.0] — 2026-12-03

Cada rol ve lo suyo, y cada dato se pide una vez y aparece solo donde debe. Lo deja así la auditoría de V-0035, página
por página y rol por rol, en la web y en la app (`docs/auditoria/v0035.md`):
- el administrador modera y no vende ni compra;
- las rutas de la app revisan el rol, como las de la web;
- el teléfono y los enlaces se escriben una sola vez, en la cuenta, y se publican solo si la persona lo autoriza.

**Es versión menor** porque cambia el contrato de la API: los perfiles de artista y de músico devuelven `contact` en
lugar del teléfono, los correos y los enlaces de antes.

**Tiene una migración de datos** (`users.0009`) que pasa el contacto de los perfiles a la cuenta sin perder nada, y
avisa en la bandeja a quien lo tenía público. Las columnas viejas se conservan en esta versión.

### Cambia

- **Las rutas de la app ahora revisan el rol (V-0035).** Quien llega por un enlace o un aviso a una pantalla que su rol no tiene (publicar una obra, el carrito del administrador, los pagos de artista del gestor…) vuelve al inicio con «Esa página no está disponible para tu cuenta.», igual que en la web. Sigue la matriz de roles de V-0035.
- **El perfil de músico en la app muestra sus plataformas y su contacto, como la web (V-0035).** Spotify, SoundCloud y Apple Music, y el teléfono y los enlaces que el músico publicó. Antes la app no mostraba nada de eso. De paso, seguir o dejar de seguir a un músico ya no le borra esos datos en pantalla.
- **El teléfono y los enlaces se escriben una sola vez, y se publican solo si la persona lo autoriza (V-0035).**
  - **Dónde se escriben:**
    - El teléfono y los enlaces (sitio web, Instagram, Facebook, TikTok y YouTube) se escriben solo en «Contacto y
      redes» de la cuenta, en la web y en la app.
    - Antes, un artista los veía pedidos dos o tres veces: en la cuenta, en el perfil artístico y en el perfil
      musical.
    - El perfil musical conserva solo las plataformas de música: Spotify, SoundCloud y Apple Music.
  - **Dónde se ven:**
    - El perfil de artista, el de músico y el organizador de un evento los muestran solo con «Mostrar mi contacto y
      mis enlaces en público» encendido. Ese interruptor viene apagado.
    - «Mi perfil» siempre muestra los propios: el correo, el teléfono y los enlaces.
  - **Ya no se publica ningún correo.** Desaparecen el correo de contacto del artista y el correo de contacto y de
    reservas del músico.
  - **Lo que ya había:**
    - Una migración pasa a la cuenta lo que estaba en los perfiles, sin perder nada.
    - Quien tenía teléfono, enlaces o un correo visibles en su perfil recibe un aviso en la bandeja para decidir si
      lo publica.
  - **Cambio de contrato de la API:**
    - Los perfiles de artista y de músico ya no devuelven `contact_phone`, `contact_email`, `booking_email`, `phone`,
      los enlaces (`website_url`, `instagram_url`, `facebook_url`, `tiktok_url`, `youtube_url`) ni los `*_handle`.
    - En su lugar traen `contact`, que viene en `null` si la persona no publicó nada.
    - Un cliente viejo que todavía mande esos campos recibe 200, y los campos se ignoran.
- **El administrador modera y no usa la tienda (V-0035).**
  - **Lo que ya no ve:** ni el carrito, ni los favoritos, ni «Mis compras», «Agregar al carrito», «Pujar» o «Seguir», en la web y en la app. Sigue moderando: obras, subastas, eventos, pagos a artistas y el detalle de cualquier orden para dar soporte.
  - **El back lo respalda:** el carrito, los favoritos, el checkout, «Mis compras», rechazar una oferta, iniciar un pago, pujar y seguir le responden 403 con «El administrador modera la plataforma: no compra, no puja, no sigue ni guarda favoritos.»
  - **Por la URL:** en la web, quien entra a una página que su rol no tiene recibe «Esa página no está disponible para tu cuenta.» y vuelve al inicio. Antes lo llevaba al inicio sin decirle nada.

### Correcciones

- **El apellido, con la misma regla en la web, la app y el back (V-0035).** Todos los roles tienen nombre y apellido, como pide el registro. Al guardar el perfil sin apellido, el aviso sale en ese campo con «Escribe tu apellido para guardar los cambios», y el back también lo rechaza.
  - **Antes:** la web decía solo «Requerido», la app no lo validaba y al artista ni siquiera le mostraba el apellido.
- **El único administrador ya no puede eliminar su cuenta (V-0035).** «Eliminar cuenta» responde 409 con «Eres el único administrador: crea otro antes de eliminar tu cuenta.», en la web y en la app, para que la plataforma no se quede sin quien modere. Quitarle el rol o suspenderlo desde el panel ya estaba impedido (#210).
- **El administrador ya no aparece como vendedor (V-0035).** En la app ya no ve «Publicar obra» ni «Abrir subasta», y en «Mi perfil» desaparecen las obras, las ventas y las estadísticas de artista. Modera igual que antes (aprobar, rechazar, editar y eliminar lo ajeno) y sigue creando eventos.
  - **El back lo respalda:** si quien no es artista intenta crear una subasta, abrir «Mis pagos», ver o cambiar los datos de pago o crear un perfil musical, recibe 403. Antes, crear la subasta daba un 400, los datos de pago un 404, «Mis pagos» respondía vacío y cualquier cuenta podía crear un perfil musical.

## [1.13.1] — 2026-12-03

Encontrar a alguien en los directorios es más fácil. Artistas y Músicos traen filtros: disciplina, ciudad, oficio y
respaldo, o género, ciudad, tipo y verificados, cada uno con su orden. En la web los filtros quedan en la URL. La foto
de perfil se abre en grande, y los buscadores ya no se cortan en un celular. Es versión de parche, como se pidió en
V-0034: la API solo agrega parámetros y dos rutas de consulta, sin romper nada, y no hay migraciones.

### Nuevo

- **Filtros del directorio de artistas en la API (V-0034).** `GET /api/v1/artists/` filtra por `discipline`, `city`, `service` (oficio) y `endorsed` (respaldo de Corpocarnaval).
  - Se combinan con la búsqueda y el orden.
  - No distinguen mayúsculas; un valor que no existe da la lista vacía y un `endorsed` mal escrito, 400.
  - `artists/filter-options/` y `musicians/filter-options/` dan los valores para los filtros (disciplinas, ciudades y oficios; ciudades de los músicos).
  - En músicos, `city` y `region` dejan de distinguir mayúsculas.
- **La foto de perfil se abre en grande (V-0034).** Al tocar la foto de un artista (perfil y directorio), de un músico (perfil) o la propia («Mi perfil» y «Editar perfil»):
  - **App:** se abre a pantalla completa, con zoom de dos dedos o doble toque, y se cierra deslizando hacia abajo o con la X. En «Editar perfil», cambiarla es el botón de la cámara.
  - **Web:** se abre en un visor que se cierra con Esc, con la X o tocando fuera, con el foco dentro mientras está abierto. La tarjeta del directorio de artistas ahora muestra la foto.
  - Sin foto (solo la inicial), no se abre nada.
- **Filtros en los directorios de Artistas y Músicos, en la web y la app (V-0034).**
  - **Artistas:** disciplina, ciudad, oficio, «Con respaldo de Corpocarnaval» y el orden (más recientes, nombre o más seguidos).
  - **Músicos:** género, ciudad, tipo de agrupación, «Solo verificados» y el orden (más populares, más seguidos o más recientes).
  - Se combinan con la búsqueda, dicen cuántos resultados hay y se quitan de a uno o todos con «Limpiar».
  - **Web:** los filtros van en la URL (`/artists?ciudad=Pasto&respaldo=si`), así que se pueden compartir y «atrás» vuelve a ellos.
  - **App:** «Filtros» abre un panel; cada filtro elegido queda como una píldora bajo el buscador y sigue ahí al volver de un perfil.

### Cambia

- **Los buscadores ya no se cortan en un celular (V-0034).** «Buscar artistas», «Buscar músicos», «Buscar obras», «Buscar eventos» (app) y «Buscar usuarios» (administración, web) caben en 360 px, también con el texto grande de accesibilidad. Antes, Artistas decía «Buscar por nombre, disciplina, ciudad u ofi…». La búsqueda sigue buscando en los mismos campos.

### Correcciones

- **Músicos (app) mostraba solo los primeros 20.** Ahora la lista carga más al llegar al final, y el conteo dice el total de músicos (antes decía «N artistas» y contaba solo los cargados).
- **El visor de la foto quedaba debajo de la barra superior (web).** Abierto desde un perfil, la barra tapaba la parte de arriba de la foto y la X para cerrar. Ahora va por encima de todo.

## [1.13.0] — 2026-12-03

La música gana su lugar: «Música recomendada para ti» en el inicio, al mismo nivel que las obras, y una pestaña
Artistas en la barra con Artistas | Músicos. Tienda y Subastas comparten pantalla con sus pestañas, y el Catálogo y el
calendario del inicio se quedan. Es versión menor: la respuesta de recomendaciones agrega `music` sin romper la API,
las rutas de siempre siguen funcionando y no hay migraciones.

### Nuevo

- **Música recomendada (#526).** `GET /api/v1/artworks/recommendations/` trae también `music`, con temas de músicos activos:
  - primero los de los músicos que la persona sigue;
  - después los de sus géneros de interés (los de esos músicos y los que consultó hace poco, `?genres=`);
  - y, para completar, lo nuevo y lo de los músicos más seguidos.

  Cada tema trae su músico, con los géneros y si ya lo sigue. Nunca la música propia ni repetida. Sin sesión, lo nuevo y lo más seguido.
- **«Música recomendada para ti» en el inicio, en la web y en la app (#526),** al mismo nivel que las obras recomendadas.
  - Cada tema trae su reproductor (el video de YouTube o el audio en la web; en la app, los mismos enlaces del detalle del músico), el músico, que lleva a su perfil, sus géneros, el motivo y «Seguir», con el estado al día en todas las pantallas.
  - Sin sesión, «Música nueva y lo más seguido».
  - Motivos nuevos en el glosario: «Músico que sigues», «Por tus géneros», «Nuevo» y «Lo más seguido». La música ya no usa «Popular esta semana», porque se ordena por los seguidores.

### Cambia

- **Navegación: Artistas | Músicos y Tienda | Subastas (#526).**
  - **App:** la barra es Inicio · Catálogo · Artistas · Tienda · Eventos · Perfil. Artistas lleva arriba las pestañas Artistas | Músicos, y Tienda, Tienda | Subastas; antes, Subastas tenía su propia pestaña y Artistas no estaba en la barra.
  - **Web:** la barra es Catálogo · Artistas · Tienda · Eventos, con las mismas pestañas internas.
  - Cada pestaña conserva su ruta, así que `/artists`, `/musicians`, `/marketplace` y `/auctions` siguen funcionando y abren la pestaña que les toca, y la barra marca su sección.
  - «Descubre tu sonido» sigue en Músicos.
  - Las pestañas tienen su propio fondo, para que el texto cumpla el contraste en claro y oscuro.

## [1.12.0] — 2026-12-03

La prueba piloto completa dentro de la plataforma: el QR de un solo uso, el consentimiento con la firma en la pantalla,
las tareas, el cuestionario, el PDF de cada participante y los resultados en .xlsx, sin Google Form ni hoja de Google.
También trae el contacto y las redes solo para quien los publica, la política de privacidad 1.6 sin detalles técnicos
y el estado de los botones al día en todas las pantallas. Es versión menor: agrega modelos, campos y endpoints sin
romper la API; `PATCH /users/me/` ahora rechaza los enlaces del comprador y del administrador, que esta versión de la
web y de la app ya no manda. Tres migraciones: `pilot.0002` agrega el enlace de un solo uso, las notas, los
incidentes y las respuestas del piloto; `users.0008` borra los enlaces del comprador y del administrador; y
`musicians.0004` completa los seguimientos a medias entre el perfil de artista y el de músico. Dependencias nuevas del
backend: `fpdf2`, `openpyxl` y `segno`.

### Nuevo

- **La prueba piloto dentro de la plataforma (#515).**
  - La consola «Monitoreo del piloto» crea la sesión solo con el perfil y el cliente: el código del participante (P01, P02…) y el observador salen solos.
  - Cada sesión muestra un QR y un enlace de un solo uso, que vence a las 12 horas, con «Copiar enlace». El código de 6 letras queda de respaldo en «¿No funciona el QR?».
  - En la app, el QR abre la app (App Link en `/piloto/`); sin la app, abre la web.
  - El participante firma el consentimiento informado en la pantalla, con el dedo o el mouse, antes de la T1. Al terminar las tareas responde el cuestionario: sobre usted, su forma de trabajar hoy (solo lo de su perfil), el SUS y la utilidad. El puntaje SUS lo calcula el servidor.
  - Las notas por tarea y los incidentes del observador quedan en la plataforma.
  - «Descargar el PDF» de cada participante, con la firma, y «Descargar resultados (.xlsx)» sobre la plantilla `Resultados_piloto.xlsx`, solo con códigos. Lo que escribe el participante va como texto en el .xlsx.
  - «Borrar datos personales del piloto» borra el nombre, el documento y la firma al terminar el estudio.
  - `importar_respuestas_piloto` carga por código las respuestas que ya estaban en la hoja de Google. Sale el Apps Script.
  - El protocolo y el formato `.docx` y la guía del piloto, al día.

### Cambia

- **Contacto y redes solo para quien los publica (#518).** El comprador y el administrador ya no ven el sitio web, Instagram, Facebook, TikTok, YouTube ni el interruptor «Mostrar mi contacto y mis enlaces en público», porque nunca se publican (Ley 1581, principio de finalidad).
  - Conservan el nombre, el apellido, el teléfono y la foto. En la app, su teléfono queda en «Sobre ti».
  - El gestor cultural y el artista siguen igual.
  - `PATCH /users/me/` responde 400 si esos roles mandan un enlace con valor o el interruptor encendido. Lo vacío se acepta.
  - Una migración de datos borra los enlaces y apaga el interruptor de las cuentas de comprador y administrador. Pasar una cuenta a uno de esos roles también los borra.
  - La política de privacidad pasa a la versión 1.6.
- **La política de privacidad, sin detalles técnicos de la configuración (#520).** «Medidas de Seguridad» lo dice en lenguaje llano: la contraseña protegida, la información cifrada, la sesión que vence, el acceso por rol, el límite de intentos y los datos de pago ocultos en parte. Ya no nombra algoritmos, duraciones, el framework ni cifras de límites, que no le dicen nada a quien la lee y le ahorran trabajo a un atacante. Los proveedores siguen nombrados (Ley 1581), sin detalles técnicos. Va dentro de la versión 1.6. Una prueba en la web y otra en la app fallan si vuelven esos términos.

### Correcciones

- **Seguir a alguien queda al día en todas las pantallas (#522).**
  - En la app, «Seguir» / «Siguiendo» sale de lo que trae cada músico del servidor, con lo que la persona cambió en la sesión encima. Antes dependía de una lista que se pedía una sola vez y, si fallaba o llegaba antes de iniciar sesión, mostraba «Seguir» a todos.
  - Seguir en el detalle y volver a la lista ya dice «Siguiendo», sin recargar.
  - El perfil de artista y el de músico de una persona se siguen juntos: seguir o dejar de seguir uno hace lo mismo con el otro, en el servidor y con los dos contadores. Una migración de datos completa los que estaban a medias.
  - `artists/{slug}/follow/` responde también `following`, como el de músicos.
  - En la web, el perfil guarda lo que respondió el servidor y vuelve a pedir el otro perfil, los directorios y las listas de seguidores y seguidos. El artista ya no arrastra el estado de otro artista al cambiar de página.
- **Pujar deja al día la sala y la lista de subastas, en la web y en la app (#522).** El precio de la sala no depende de que el socket esté conectado, y al volver, la lista y «Mis subastas» muestran el precio nuevo.
- **La campana de la app ya no se queda con una notificación de más (#522).** El contador se vuelve a pedir cuando el servidor confirma la lectura, no antes.

## [1.11.0] — 2026-12-03

Perfil, contacto y redes para todos los roles: el menú de la cuenta con la foto en la web, «Editar perfil» en la app
para quien compra, el gestor y el administrador, y el contacto del organizador en sus eventos, publicado solo con
permiso. También trae el pago de subastas: recordatorios, la oferta al segundo postor, el reintento de un pago
rechazado y el bloqueo de pujas a quien no paga. Es versión menor: agrega campos y endpoints sin romper la API. Las
cuatro migraciones solo agregan campos: el contacto y las redes de la cuenta, el conteo de subastas sin pagar del
usuario, los recordatorios de la orden y la oferta al segundo postor de la subasta.

### Nuevo

- **Menú de la cuenta con la foto, en todas las páginas de la web (#512).**
  - Con sesión, la barra muestra la foto (la de la cuenta o, del artista, la de su perfil artístico o musical; si no hay, la inicial) y el nombre corto.
  - El menú cambia según el rol: «Mi perfil» y «Cerrar sesión» para todos; quien compra, «Mis pedidos» y «Favoritos»; el artista, su panel, «Perfil artístico», «Perfil musical» si lo tiene, «Mis pagos» y «Datos de pago»; el gestor, «Eventos»; el administrador, su panel.
  - Se abre y cierra con teclado (Esc) y al tocar fuera; en el celular va arriba del menú.
  - «Mi panel» ya no lleva a quien compra al catálogo.
- **Contacto y redes en la cuenta de cualquier rol, con privacidad (#512).**
  - Sitio web, Instagram, Facebook, TikTok, YouTube y el teléfono opcional, en «Mi perfil» (web) y «Editar perfil» (app).
  - Solo el gestor cultural y el artista pueden publicarlos, con «Mostrar mi contacto y mis enlaces en público», apagado por defecto. Los de quien compra y del administrador nunca se publican.
  - El evento muestra «Organiza: nombre» con los enlaces y el teléfono publicados; del artista y del músico mandan los de su perfil.
  - La política de privacidad (versión 1.5) explica el teléfono y las redes.
- **«Editar perfil» de la app para todos los roles (#512):** nombre, apellido, teléfono y foto para quien compra, el gestor y el administrador.
- **Perfil musical con los mismos enlaces y contacto en la web y la app (#512):** Spotify, YouTube, SoundCloud, Apple Music, sitio web, Instagram, TikTok, los correos de contacto y de reservas y el teléfono, con los mismos textos, límites y validación.
- **Pago de subastas: recordatorios, oferta al segundo postor y pujas bloqueadas (#508).**
  - Quien gana tiene 48 horas para pagar. Le llega un recordatorio 24 horas y 2 horas antes del plazo, una sola vez cada uno.
  - Si el plazo vence sin pago, la obra se le ofrece a quien hizo la segunda mejor puja, por el monto de su puja y con otras 48 horas. Puede pagarla o tocar «No me interesa»; se ofrece una sola vez. Si tampoco la paga, o no hubo segunda puja, la obra vuelve al catálogo.
  - A la artista le llega un aviso cuando el ganador (o el segundo postor) no paga, con lo que pasó con su obra.
  - Quien no paga dos subastas ganadas queda con las pujas bloqueadas: se le avisa, el servidor rechaza sus pujas y la web y la app no dejan pujar. En «Usuarios», el administrador las filtra con «Pujas bloqueadas» y las habilita con «Habilitar pujas».
  - La sala de la subasta y el aviso de ganador dicen la regla: «Si ganas, tienes 48 horas para pagar. Si no pagas dos subastas ganadas, se bloquean tus pujas.»
  - Si Wompi rechaza el pago antes del plazo, la obra sigue reservada: la orden rechazada se reemplaza por otra con el mismo monto y el mismo plazo, y llega el aviso «Pago rechazado» («Tu pago fue rechazado. Puedes intentarlo de nuevo antes del …»). En la web y en la app la orden nueva dice «Paga antes del …», y el resultado del pago rechazado lleva a reintentar. Un rechazo que llega después del plazo cuenta como no pagar.
  - Al cerrar, si la puja más alta es de una cuenta con las pujas bloqueadas o inactiva, gana la siguiente puja elegible, por su monto.
  - Las tres migraciones solo agregan campos: el conteo de subastas sin pagar del usuario, los recordatorios de la orden y la oferta al segundo postor de la subasta.

### Correcciones

- **El teléfono del perfil musical se valida como el de la cuenta (7 a 15 dígitos).**
- **Pagos a artistas: «Por pagar» y «Pagado» ya no dependen de la pestaña.**
  - Los totales se calculaban después de filtrar por estado. En «Pendientes» siempre decía «Pagado: $0», y en «Pagadas», «Por pagar: $0».
  - Ahora son los de todas las liquidaciones (o las del artista elegido), en cualquier pestaña.
- **Calendario de eventos: el nombre del evento se lee bien en tema claro.**
  - El texto tomate sobre el fondo gris del día tenía un contraste de 4,44:1, por debajo del 4,5:1 de WCAG AA (axe, en la portada y en `/events`).
  - Ahora el chip va sobre el fondo de tarjeta: 4,99:1 en claro, y en oscuro sigue pasando.
- **El asistente de la web da la dirección actual, `https://narinocultura.uk`.**
  - Para ver la web o descargar la app, respondía con la dirección vieja, `narinocultura.up.railway.app`.
  - El monitor de disponibilidad y el README también usan ya el dominio actual.

## [1.10.0] — 2026-12-03

La prueba piloto guiada: los tiempos, las ayudas y los errores salen de la sesión del participante, en la app o en la
web. También trae las notificaciones push en el celular, el panel de administración ordenado y usable en el celular, y los correos con la identidad de la web. Es versión menor:
agrega funcionalidades y endpoints sin romper la API. Las dos migraciones solo agregan tablas (los celulares
registrados para push y las sesiones del piloto guiado).

### Nuevo

- **Notificaciones push en el celular (#493).**
  - Cada aviso de la bandeja (pagos, ventas, subastas, eventos…) llega también como notificación al celular de la persona.
  - Al tocarla, la app abre lo mismo que el aviso de la bandeja y lo marca como leído. Con la app abierta, el aviso aparece abajo con «Ver».
  - El celular se registra al iniciar sesión, si la persona da permiso, y se quita al cerrarla. Si la sesión expira o se borra la cuenta, también deja de recibir.
  - Se usa Firebase Cloud Messaging. Sin su configuración el push queda apagado y todo sigue igual que antes (ver `narino_mobile/docs/PUBLICACION.md`).
- **Prueba piloto guiada: los tiempos, las ayudas y los errores salen de la sesión del participante (#496, #498, #499, #501).**
  - El participante toca «Vengo a la prueba piloto» en el login, en la app o en la web, y pone el código que le da el observador. En todas las pantallas aparece una franja con la tarea, su instrucción y el tiempo: arriba en la app, abajo en la web.
  - Con «Empezar» corre el tiempo. La plataforma detecta sola cuándo terminó la tarea, con los mismos criterios de la evidencia del piloto, y pasa a la siguiente.
  - «Necesito ayuda» cuenta una ayuda. Con más de dos, o con «No pude», la tarea queda como N. Cada dato que la plataforma rechaza durante una tarea cuenta como error. El resultado S/A/N se calcula solo.
  - La consola «Monitoreo del piloto» de la web crea la sesión de cada participante y da el código de ingreso. Muestra en vivo el estado, el tiempo, las ayudas, los errores y el resultado de cada tarea. El observador solo agrega notas e incidentes y envía a la hoja de Google con el mismo formato de siempre.
  - El backend guarda el código del participante, el perfil, las horas y los conteos, sin nombre ni documento. Las sesiones se borran desde la consola. El consentimiento del cuestionario ahora dice que la plataforma registra cada tarea.

### Cambiado

- **Panel de administración: menú siempre a la vista y secciones ordenadas (#504).**
  - Todas las secciones comparten un marco con el menú: una columna a la izquierda en el computador y una franja deslizable bajo la barra en el celular. Antes, para cambiar de sección había que volver al resumen.
  - El menú agrupa las secciones (General, Moderación, Dinero, Seguimiento). Obras, Eventos y Subastas muestran cuántas esperan revisión.
  - Cada sección usa el mismo encabezado y el mismo ancho. Antes, el título quedaba muy abajo, con un espacio vacío arriba, y no se alineaba con el contenido.
  - Resumen: cifras compactas, en dos columnas en el celular, y todas llevan a su sección. «Por revisar» junta obras, eventos y subastas. Las transacciones recientes caben en el celular. Se quitó «Estado de la plataforma», que siempre decía «Operativo» sin consultar nada.
  - Usuarios: en el celular cada persona es una tarjeta con su rol, su estado y sus acciones. Antes, la tabla escondía esas columnas. La columna «Email» ahora se llama «Correo».
  - Eventos: pestañas Por aprobar, Publicados y Calendario. El calendario ya no repite el título «Agenda cultural / Eventos».
  - Subastas: además de la cola de aprobación, se pueden ver las que están en curso, finalizadas o canceladas, con el precio, las pujas y el enlace a la sala.
  - Obras: al rechazar una obra se escribe el motivo que le llega al artista. Antes siempre era «No cumple los requisitos».
  - Rechazar o eliminar usuarios, obras, eventos y subastas se confirma en el diálogo de la plataforma, no en el aviso del navegador.
  - Transacciones y Registro de avisos se ven como tarjetas en el celular. Los filtros de Pagos a artistas se deslizan de lado en vez de partirse en dos renglones.

### Correcciones

- **Tarjetas de toda la web: el relleno ya no se suma dos veces (#505).**
  - Las tarjetas con cabecera o contenido sumaban su relleno al de la tarjeta: 44 px por lado. En el celular, formularios como «Editar perfil» o «Datos de pago» perdían casi 90 px de ancho.
  - Ahora el relleno es uno solo, y las imágenes de las tarjetas de obra llegan al borde.
- **Perfil del artista: el campo «Oficios y servicios» ya no se ve cortado (#505)** al lado del botón «Agregar».
- **Subastas: un visitante puede ver la sala sin iniciar sesión (#505).**
  - Antes, tocar una subasta desde el listado lo mandaba al login, aunque el precio, las pujas y la conexión en vivo ya eran públicos.
  - Ahora ve la sala, y para pujar le aparece «Iniciar sesión», que lo devuelve a la misma subasta.

- **Los correos y las páginas de la cuenta tienen la identidad de la web (#503).**
  - Los 14 correos todavía usaban la identidad anterior: café volcán, oro andino y letra con serifas. Ahora tienen la «N» con el degradado naranja a magenta, la serpentina de colores, el botón azul y la descripción oficial en el pie.
  - «Te pagamos una venta» y «Mantén tu perfil al día» saludaban dos veces.
  - Las páginas de respaldo del backend también tienen ahora la marca, en tema claro u oscuro. Antes, el enlace «Verifica directamente aquí» abría un título suelto sin estilo, y la página para restablecer la contraseña usaba otros colores.
  - En la web, «Recuperar contraseña», «Define tu nueva contraseña» y la verificación del correo usan la misma tarjeta del login. Antes, el título quedaba pegado al menú y se repetía dentro de la tarjeta.
  - La contraseña nueva muestra la regla de 8 a 128 caracteres antes de escribirla.
- **Pagos a artistas: la fecha de pago propuesta es la de hoy en Colombia (#500).**
  - El formulario «Marcar pagada» proponía la fecha del navegador. Desde las 7 p. m. de Colombia, un navegador en UTC o en una zona más al este ya proponía mañana, y el backend respondía «La fecha de pago no puede ser posterior a hoy.».
  - Ahora la fecha propuesta y la máxima salen del mismo «hoy» que usa el backend (America/Bogota).
- **Detalle de un evento: el afiche se ve entero (#492).**
  - Antes se recortaba para llenar la cabecera, y en un afiche vertical se perdían la fecha y el lugar.
  - Ahora se ve completo sobre una copia desenfocada de sí mismo. Al tocarlo, en la app se abre a pantalla completa con zoom, y en la web se abre la imagen completa.
- **App: la inscripción a un evento se mantiene al salir y volver a entrar (#492).**
  - El botón cambiaba, pero el evento quedaba guardado en memoria con el estado de antes. Al volver a entrar decía otra vez «Inscribirme».
  - Ahora, al inscribirse o cancelar, se vuelve a pedir el evento al servidor. Al cerrar sesión también se borra esa copia, para que otra cuenta no vea la inscripción de la anterior.
- **App: un enlace abierto sin sesión se conserva al iniciar sesión (#495).**
  - Un App Link, como el regreso de un pago de Wompi, abierto con la sesión cerrada llevaba al login y, al entrar, al inicio: se perdía adónde iba.
  - Ahora el login vuelve a ese enlace. Solo se siguen rutas de la propia app.

## [1.9.0] — 2026-12-02

Pagos a los artistas, la consola de monitoreo de la prueba piloto y una sola regla para validar todo lo que se sube.
Un pago fallido devuelve las obras al carrito, y la app muestra el resultado al volver de Wompi. Es versión menor:
trae funcionalidades nuevas sin romper la API. Las tres migraciones agregan tablas (datos de pago y liquidaciones) o
cambian el tipo del campo del avatar, sin tocar datos.

### Correcciones

- **Pago fallido o vencido: las obras vuelven al carrito (#479).**
  - Antes, al rechazarse o vencer el pago de una compra directa, la orden se cancelaba y las obras volvían solo al catálogo. Quien regresaba al carrito no las encontraba.
  - Ahora las que siguen disponibles vuelven al carrito del comprador. Las que ya no lo están se avisan en la bandeja, con un enlace al carrito.
  - Pagar de nuevo abre una orden nueva: Wompi no deja reutilizar la referencia de un pago terminado.
- **Una anulación de Wompi (`VOIDED`) sobre una orden pagada la marca reembolsada (#479).** Antes se ignoraba.
- **Restablecer la contraseña sin mostrar el código del enlace (#483).**
  - **Con el enlace del correo:** la web ya no muestra el código. Lo guarda en el formulario y lo quita de la dirección, y solo pide la contraseña nueva («Define tu nueva contraseña»).
  - **Sin el enlace:** se escribe en «Código del correo», sin autocompletar.
  - **Textos:** ningún mensaje visible dice «token». El enlace vencido es «El enlace o el código no es válido o ya venció. Pide uno nuevo.»; la verificación sin código, «No se encontró el enlace de verificación.». Los textos están en `docs/GLOSARIO.md`, con pruebas en el backend, la web y la app.
  - **Referrer-Policy:** la web declara `strict-origin-when-cross-origin`, así que la dirección completa no viaja a otros sitios.
- **App: al cerrar sesión y entrar con otra cuenta, la app ya no se queda con datos calculados sin sesión (#487).**
  - El rol quedaba vacío: a un comprador se le pedía la disciplina como si fuera artista al editar su perfil.
  - Los avisos decían «Tu sesión expiró» recién iniciada la sesión.
  - Al iniciar sesión se descartan esos datos, y la bandeja de avisos se pide cada vez que se abre la pantalla.
- **App: la prueba de publicar una obra ya no depende de la carga del equipo (#489).**
  - Esperaba 300 ms de reloj real a que se leyera la foto del disco, y con el equipo ocupado fallaba sin que hubiera un error.
  - La parte del formulario con la foto ahora se arma en un provider (`archivoParaSubirProvider`), como su lectura. Las pruebas lo cambian por bytes en memoria y ya no esperan.
- **Iniciar sesión guarda el último acceso (#486).** El inicio de sesión no llenaba `last_login`, aunque `SIMPLE_JWT` pide `UPDATE_LAST_LOGIN`. El panel de administración no mostraba el último acceso, y el piloto no podía confirmar la tarea T1.

### Mejoras

- **App: al volver de Wompi se ve el resultado del pago (#479).**
  - El checkout lleva `redirect-url`, que es `/payment/pending/<orden>` de la web. Android la abre en la app (App Link verificado con `.well-known/assetlinks.json`), y la app espera la confirmación y muestra el resultado.
  - Sin la app, la web muestra la misma página.
- **Pruebas por medio de pago (#479).** Tarjeta, PSE, Nequi y botón Bancolombia, con cada estado del webhook, en compra directa y en subasta. El e2e también cubre un pago rechazado que devuelve la obra al carrito.
- **Pagos a los artistas (#480).**
  - El comprador le paga todo a la plataforma. Al aprobarse el pago (compra directa u orden de subasta), queda una **liquidación** por artista y orden, con el valor bruto, la comisión de la plataforma (`PLATFORM_COMMISSION_PERCENT`, por defecto 0) y el neto.
  - Un webhook repetido no la duplica. Si el pago se reembolsa antes de transferirle al artista, queda anulada.
  - **«Datos de pago»:** el artista registra el titular, su documento y una cuenta bancaria o un Nequi, en la web y en la app. Solo él y un administrador los ven completos; en «Mis pagos» la cuenta va enmascarada.
  - **«Mis pagos»:** lo que falta por pagarle, lo ya pagado y cada liquidación, en la web y en la app.
  - **«Pagos a artistas»:** el administrador registra cada transferencia en la web, con su fecha y su referencia. El artista recibe el aviso «Te pagamos una venta» en la bandeja y por correo.
  - Las migraciones solo agregan tablas.
- **Prueba piloto: monitoreo, cuestionario y formato automáticos (#486).**
  - **Consola «Monitoreo del piloto»** (`/admin/pilot`): cronómetro por tarea T1 a T7, resultado, errores, ayudas e incidentes. La plataforma confirma el criterio de éxito de cada tarea con los datos de la cuenta del participante (`admin/pilot/evidence/`).
  - **Script de Google** (`docs/piloto/apps-script`): crea el cuestionario del participante y recibe el monitoreo. Con los dos, arma el formato del participante, lo envía en PDF para firmar y deja las filas listas para `Resultados_piloto.xlsx`.
  - La consola avisa cuando una tarea pasa del tiempo máximo o de dos ayudas sin estar marcada N.
- **Todos los archivos que se suben se validan con la misma regla (#478).**
  - El formato se reconoce por los primeros bytes del archivo, no por la extensión. Cada campo tiene su tope y su mensaje:

    | Campo | Formatos | Tope |
    |---|---|---|
    | Imagen principal y galería de la obra, fotos de artista y de músico, avatar | JPEG, PNG, WebP o HEIC | 10 MB |
    | Miniatura de la obra musical | JPEG, PNG, WebP o HEIC | 5 MB |
    | Audio de la obra musical | MP3, M4A, OGG o WAV | 20 MB |

  - El afiche y el portafolio ya validaban así: ahora usan el mismo validador, con los mismos mensajes.
  - Las subidas desde el panel de administración (`/admin/`) pasan por la misma regla, campo por campo.
  - La web y la app avisan los formatos y el tope antes de elegir el archivo. También rechazan lo que el servidor no aceptaría, sin subirlo.
  - El avatar sigue la misma regla: admite HEIC y ya no admite otros formatos, como GIF. La migración solo cambia el tipo del campo y no toca datos.

## [1.8.7] — 2026-12-01

La app tiene el signo nuevo de la marca, y el repositorio, plantillas de issues y de PR. Sin cambios en el backend ni
en la web.

### Mejoras

- **App: ícono y pantalla de inicio con la «N» de la marca (#374).**
  - Es la «N» blanca sobre el degradado naranja → magenta, el mismo trazo que el favicon de la web. Reemplaza a la montaña.
  - En Android 12+, la pantalla de inicio muestra el signo en círculo sobre el fondo claro u oscuro; antes salía la montaña dentro de un círculo magenta.
  - `tool/generar_iconos.py` regenera todos los íconos.
- **Repositorio: plantillas de issues y de PR (#375).**
  - Las plantillas son historia de usuario, tarea, caso de prueba y error, cada una con su definición de terminado.
  - El README tiene una sección nueva: «Cómo se organiza el trabajo».

## [1.8.6] — 2026-12-01

Accesibilidad de la web con el teclado y en el validador del W3C, endurecimiento del backend y la medición de
escrituras en el repositorio. Sin migraciones.

### Correcciones

- **Web: el calendario de eventos se usa con el teclado (#364, WCAG 2.1.1).**
  - Cada día es un botón dentro de una rejilla de WAI-ARIA, y solo uno queda en el orden de tabulación.
  - Las flechas mueven un día o una semana, Inicio y Fin van a los extremos de la semana, y RePág y AvPág cambian de mes.
  - Enter o Espacio eligen el día. El lector de pantalla anuncia la fecha completa y sus eventos.
- **Web: sin errores propios del W3C en las páginas con sesión (#365).**
  - Los títulos del panel siguen el orden h1 → h2, con el mismo aspecto.
  - Las pestañas del historial de subastas tienen su panel.
  - Los filtros de notificaciones son botones que se activan.
- **Backend: endurecimiento (#366 y #368).**
  - Seis ajustes internos sin cambios visibles.
  - Dos reglas nuevas:
    - solo una cuenta de artista crea o modifica obras;
    - una cuenta con la puja más alta en una subasta activa no se puede eliminar hasta que la subasta cierre (409).

### Pruebas y herramientas

- **RNF07: la medición de escrituras con PostgreSQL queda en `tools/rendimiento/` (#363)**, y se puede reproducir.
- **El kit de la prueba piloto queda en `docs/piloto/` (#367).**

## [1.8.5] — 2026-12-01

Hotfix del backend: las fotos y afiches subidos desde la 1.8.4 no se veían. Sin migraciones.

### Correcciones

- **Imágenes subidas con la URL duplicada (404).** django-cloudinary-storage usa por defecto `MEDIA_URL` como
  prefijo y pedía a Cloudinary la carpeta `https://res.cloudinary.com/<cloud>/musicians/profiles`. Cloudinary
  guardó `https:/…` (una barra) en el identificador y la librería le volvió a anteponer el dominio, así que la web
  mostraba `https://res.cloudinary.com/<cloud>/https:/res.cloudinary.com/…` y la imagen no cargaba. Ahora
  `CLOUDINARY_STORAGE["PREFIX"]` es vacío: la carpeta es la ruta relativa y la URL es la estándar
  (`image/upload/v1/<id>`), que también sirve los archivos subidos antes. Las imágenes que quedaron con la URL
  duplicada hay que volver a subirlas.

## [1.8.4] — 2026-12-01

Hotfix del backend: subir una foto con un nombre de archivo largo respondía 500. Una migración por app que solo
amplía columnas.

### Correcciones

- **Fotos y archivos con nombres largos.** La foto de perfil de un músico llamada como las guarda el teléfono
  («WhatsApp Image 2026-11-30 at 7.36.12 PM (1).jpeg») hacía pasar la ruta de los 100 caracteres de la columna y
  PostgreSQL rechazaba el guardado (`PATCH /musicians/<slug>/` → 500). Ahora todos los archivos subidos (fotos de
  perfil de artistas, músicos y usuarios, obras y su galería, portafolio, afiches, audio y miniaturas) se guardan
  como `<carpeta>/<uuid>.<extensión>`, sin el nombre original, y la columna admite 255 caracteres. Los archivos ya
  subidos no cambian.

## [1.8.3] — 2026-12-01

Accesibilidad (RNF09) en las 12 pantallas principales de la app y en la web: más contraste en tema claro, áreas
táctiles de 48 y nombres que TalkBack lee una vez. El detalle de obra de la web pinta antes su foto. Dos ajustes
pequeños del backend. Sin migraciones.

### Correcciones

- **Contraste en tema claro, en la web y la app (#351).** El texto secundario pasa de `#626267` a `#4E4E53`, y la tinta
  oro de `#8A6400` a `#624600`. Sobre el orbe rosa del fondo claro llegan a 4,5:1; antes quedaban entre 3,0 y 3,6.
- **Áreas táctiles de 48 en la app (#350, #351).**
  - Ahora llegan a 48 sin cambiar cómo se ven: el zoom del detalle, los atajos de la Tienda, las pujas sugeridas, los filtros de notificaciones y los contadores del perfil.
  - Los días del calendario de eventos miden 48 en un teléfono de 390 de ancho. Los días de otro mes se anuncian deshabilitados.
- **TalkBack lee una sola vez** los atajos de la Tienda, las pujas sugeridas y los contadores del perfil (#350).
- **Web: el enlace de la portada de login y registro se llama como su texto visible (#351, WCAG 2.5.3).**
- **Backend (#360).**
  - El contador de seguidores solo baja si se borró el seguimiento.
  - Quien deja de ser administrador pierde también el acceso al panel de Django.

### Mejoras

- **Web: el detalle de obra pide el artista después de la foto principal (#359, RNF08).** En un A/B local, el LCP del
  detalle con foto pasa de 3,87 a 3,39 s, sin cambios en la portada ni en el catálogo.

### Pruebas

- **Pautas de accesibilidad en las 12 pantallas principales de la app, en claro y oscuro (#350, #351).** Se evalúan el área táctil, la etiqueta y el contraste.
  - El contraste se mide con `ContrastePeorCaso`: el color real del texto contra el peor caso de su fondo.
  - La pauta de Flutter daba fallas falsas sobre los orbes del fondo.
- **axe completo en la web** (WCAG 2.0 y 2.1, A y AA), en 16 páginas y 2 temas: 0 violaciones.

## [1.8.2] — 2026-12-01

Lo que salió de las pruebas móviles en un teléfono real (V-0017 y V-0018). La web y la app limitan los montos y los
textos igual y con los mismos avisos, sin recortar lo que ya estaba guardado. La app explica una conexión no segura,
deja pagar en horizontal sin tapar el total y ya no falla al deshacer después de salir de una pantalla. La imagen del
detalle de obra se anuncia bien en TalkBack. Sin migraciones ni cambios en el backend, salvo el número de versión.

### Correcciones

- **Montos y textos con el mismo límite en la web y la app (#342, #344, #346; MO-EXP-02).**
  - El precio de la obra, el precio base de la subasta y la puja no pasan de $9.999.999.999, lo que guarda el backend
    (`max_digits=12, decimal_places=2`). Avisan con el mismo texto en los dos clientes. Antes, la puja no tenía tope y
    la app mandaba 11 dígitos y recibía un error.
  - Cada campo de texto corta en el mismo largo en los dos clientes: una tabla por cliente, y una prueba que compara
    las dos. Cuando el modelo tiene `max_length`, el límite es el mismo; así ningún dato guardado queda más largo.
  - Al editar un texto guardado más largo que el límite (descripciones y biografía, sin límite en el backend), la app
    ya no lo recorta en silencio: se puede corregir y borrar, pero no crecer. La reseña corta en 1000 en las dos (la app
    cortaba en 600).
- **App: «Deshacer» y «Ver carrito» después de salir de la pantalla (#347; MO-EXP-01).** El aviso sigue a la vista y su
  acción usaba la pantalla ya cerrada: «Deshacer» en Favoritos lanzaba un error y «Ver carrito» en el detalle también.
  Lo encontró la exploración libre en el teléfono; con el arreglo, la misma exploración da 0 problemas.
- **App: conexión no segura (#345; MO-SEG-03).** Ante un certificado no confiable la app no se conecta, y ahora lo dice
  («No pudimos conectarnos de forma segura…») en vez de «Ocurrió un error inesperado».
- **App: pagar en horizontal (#345; MO-EXP-03).** En un teléfono girado, el botón de pagar va al final del contenido y
  ya no tapa el total.
- **App: TalkBack en el detalle de obra (#341; MO-ACC-02).** La imagen se anuncia como imagen con el título de la obra,
  y el botón de pantalla completa dice qué hace.

### Pruebas

- **Casos móviles en un teléfono (Android 17):** MO-CONN-01 y 02, MO-SEG-01 a 03, MO-COMP-02, MO-ACC-02 y MO-EXP-01 a
  03 pasan; MO-COMP-01 (Android 7.0) instala, abre y conecta con producción. La evidencia está en la rama de
  coordinación (`evidencias/v14`).
- **Prueba intermitente arreglada (#345):** la de la cuenta regresiva usaba el reloj real; ahora el widget recibe el
  reloj y la prueba lo controla.
- **Disponibilidad (#340):** el monitor programado se agenda fuera de la hora en punto (`7,22,37,52 * * * *`).

### Documentación

- **README al día con la 1.8 (#338).**

## [1.8.1] — 2026-12-01

La web pinta antes la portada, el catálogo y el detalle de obra, porque lo secundario se pide después del contenido
principal, y su HTML queda sin errores propios. La app deja de fallar cuando una respuesta llega después de cerrar
sesión o salir de una pantalla. Las pruebas de integración y de rendimiento de la app vuelven a correr en un teléfono.
Sin migraciones.

### Mejoras

- **LCP de la web (#332, RNF08).** Lighthouse móvil local, A/B contra la 1.8.0:

  | Página | Antes | Después |
  |---|---|---|
  | Portada | 2,71 s | 2,56 s |
  | Catálogo | 3,26 s | 2,97 s |
  | Detalle de obra | 3,33 s | 3,00 s |

  El rendimiento sube de 87 a 92, de 83 a 88 y de 86 a 88, respectivamente.
  - Las recomendaciones de la portada, que están bajo el pliegue, se piden al acercarse a la pantalla, y date-fns sale
    del paquete inicial.
  - El detalle pide el artista después de pintar la obra.

### Correcciones

- **App: el estado que llega tarde ya no falla (#335).** Una petición que terminaba después de invalidar o desechar su
  provider (al cerrar sesión o al salir de una pantalla) asignaba el estado y lanzaba un error. Afectaba a 13
  notifiers: carrito, favoritos, pedidos, perfil, sesión, notificaciones y otros.
- **Web: títulos sin saltos de nivel en `/events` (#336).** El título del mes y el del día del calendario eran h3,
  justo debajo del h1 de la página; ahora son h2. Lo marcó el validador del W3C al revalidar la 1.8.0 publicada, que
  ya no tiene otros errores nuestros: solo quedan los del `<style>` de la librería sonner. El contraste da 0 violaciones
  en 16 páginas y dos temas.

### Pruebas

- **Integración y rendimiento de la app en dispositivo (#334).** En el teléfono ELI-NX9 (Android 17) pasan
  MO-IN-01 a 16 (16 de 16) y MO-PE-01 a 05 en profile (5 de 5).
  - MO-IN-01 a 16 arrancan la app una sola vez y esperan con un tope.
  - Cada caso comprueba de verdad lo que dice, también en el backend.
  - MO-PE-01 a 05 se corren con `flutter drive --profile` y guardan el resumen de sus trazas.

## [1.8.0] — 2026-11-30

La web gana movimiento y deja de saltar al cambiar de página; su HTML es válido y el contraste llega a AA. La app quita
los íconos que se movían en el fondo. Suma pruebas automáticas de seguridad y un monitor de disponibilidad. Sin migraciones.

### Funciones nuevas

- **Movimiento y microinteracciones en la web (#325).** Solo CSS, sin librerías:
  - tokens de duración y curvas;
  - respuesta al toque en los botones;
  - tarjetas que se elevan al pasar el puntero;
  - contadores que laten cuando cambian;
  - diálogos y paneles que se abren con escala;
  - listas que entran escalonadas.

  Todo respeta «reducir movimiento».
- **Cambio de página sin saltos (#325).** Cada página nueva empieza arriba, y al volver atrás recupera la posición. La
  página anterior sigue en pantalla con una barra fina de progreso hasta que llega la nueva, y el pie ya no sube.
- **Esqueletos con la forma de cada página (#326).** Las 11 páginas que cargaban con un cargador pequeño (detalle de
  obra y de evento, sala de subasta, perfiles, pedido, portafolio y formularios) dibujan un esqueleto con su alto
  aproximado.
- **Monitor de disponibilidad (#327).** Un workflow consulta cada 15 minutos la salud de la API y la portada de la web
  (RNF12). `tools/disponibilidad/disponibilidad.py` calcula el porcentaje a partir de las corridas.

### Correcciones

- **App: el fondo Carnaval ya no tiene íconos que se mueven (#328).** Se quitaron el sol que giraba, la nota, el lente y
  las partículas. Quedan los orbes de color, quietos.
- **Web: HTML válido y accesible (#330).** Lo encontraron el validador del W3C, axe y la exploración:
  - un solo `<main>`;
  - títulos sin saltos de nivel y un h1 «Eventos»;
  - los botones de la tienda ya no son un `<button>` dentro de un `<a>`;
  - las insignias azul y tomate llegan a 4,5:1, porque sus tintes claros bajan al 8 % en la web, la app y
    `docs/TOKENS_VISUALES.md`.
- **Registro con un correo ya usado (#329).** Ahora dice «Ya existe un usuario con este correo.» en lugar del mensaje por
  defecto de Django, y compara sin distinguir mayúsculas.
- **Reseñas de músicos (#329).** Publicar una exige sesión desde el permiso, antes de buscar el perfil.

### Pruebas

- **RNF01, RNF03 y RNF04 verificados con pruebas automáticas (#329):**
  - las claves se guardan con Argon2;
  - los límites de tasa de producción responden 429, y el login se corta en el intento 21;
  - una auditoría recorre las 129 combinaciones de ruta y método de `/api/v1/`: sin token solo responden las 29 públicas
    de la lista, y `admin/` rechaza a quien no es administrador.

## [1.7.1] — 2026-11-30

El asistente ya no inventa datos de la plataforma, y la web tiene una página para descargar la app (#316). Sin migraciones.

### Correcciones

- **El asistente usa los hechos reales de la plataforma (#316):**
  - las instrucciones traen la web publicada, la app solo para Android, que se descarga como APK desde la página «Descarga la app» y no está en Google Play ni existe para iOS, y lo que se puede hacer en la plataforma;
  - si una pregunta sobre la plataforma no está en esos hechos, responde que no lo sabe en lugar de inventar;
  - el respaldo por reglas responde lo mismo.

### Funciones nuevas

- **«Descarga la app» (`/app`, #316):** la página para Android 7.0 o superior, con el botón «Descargar APK», los pasos para instalarla y la aclaración de que no hay versión para iOS ni está en Google Play. El enlace queda en el pie de la web.
  - El botón apunta a `releases/latest/download/narino-cultura.apk`, que cada Release lleva adjunto.

## [1.7.0] — 2026-11-30

Incorpora los cinco requerimientos que surgieron de las entrevistas con Corpocarnaval (RF40 a RF44), en el backend, la web y la app (#314). Suma la licencia Apache 2.0 y el README del backend (#313). **Hay una migración** (ver Despliegue).

### Funciones nuevas

- **Taller o agrupación (RF41):** un perfil puede ser «Taller o agrupación» y listar a sus colaboradores con su oficio («del maestro a la costurera»), enlazados a su perfil si lo tienen.
- **Oficios y servicios (RF42):** hasta 10 por creador, visibles como etiquetas. El directorio de artistas también busca por oficio.
- **Respaldo de Corpocarnaval (RF43):** una insignia que solo el administrador marca o quita, desde el perfil público en la web (`PUT /api/v1/admin/artists/{slug}/endorsement/`). Se ve en el perfil y en el directorio de la web y de la app.
- **Contacto profesional (RF44):** correo y teléfono de contacto en el perfil, con enlace para escribir o llamar.
- **«Mantén tu perfil al día» (RF40):** una tarea diaria, a las 10:00, avisa por correo y en la bandeja al artista que lleva 30 días sin actualizar su perfil, sus obras ni su portafolio, como mucho una vez cada 30 días (`PROFILE_REMINDER_DAYS`).

### Repositorio

- **Licencia Apache 2.0** (`LICENSE`) a nombre de los tres autores.
- **`Backend/README.md`:** instalación, variables, pruebas, despliegue en Railway y tareas de Celery Beat (#313).

### Despliegue

- **Migración:** `artists/0005_requerimientos_emergentes`. Suma campos al perfil del artista (todos con valor por defecto) y crea las tablas de oficios y de colaboradores.
- **Celery Beat:** suma la tarea `send-profile-reminders`.
- **Comprobar después:**
  - la raíz responde `"version": "1.7.0"`;
  - `/health/` responde ok;
  - `GET /api/v1/artists/` trae `profile_type`, `services`, `members` e `is_endorsed`.

## [1.6.1] — 2026-11-30

Corrige el alcance del asistente y acelera el detalle de una obra en la web. Sin migraciones.

### Correcciones

- **El asistente solo responde sobre Nariño Cultura (#308):** el mensaje de la persona viaja delimitado entre etiquetas y las instrucciones fijan qué temas atiende. Ante una pregunta mezclada responde solo la parte del alcance, y una etiqueta escrita dentro del mensaje no cierra el delimitador.

### Rendimiento

- **Detalle de una obra en la web (#309):**
  - la obra se pide desde que arranca la página, antes de cargar el código de la ruta;
  - la foto principal se sirve en 400, 800 o 1200 px según la pantalla.

## [1.6.0] — 2026-11-30

Completa el backlog: los 39 requerimientos funcionales quedan implementados y la web y la app siguen iguales (55 funciones en la matriz de paridad). **Hay una migración** (ver Despliegue).

### Funciones nuevas

- **Recomendaciones por reglas (RF31, #35):** `GET /api/v1/artworks/recommendations/` (#297). El inicio de la web y de la app (#300) muestra «Recomendado para ti», o «Populares esta semana» sin sesión, con el motivo de cada obra o evento.
  - Las categorías que la persona consulta se recuerdan solo en su dispositivo: el servidor no las guarda.
- **«Fotos y videos», el portafolio multimedia del artista (#70, #298):** imágenes y videos con título y descripción, que se ordenan en el panel y se ven en el perfil público, en la web y en la app.
- **Crear cuentas desde el panel de administración (RF34, #302):** cuentas de cualquier rol, con la contraseña temporal por correo.

### Rendimiento

- **Caché y paginación (#152):**
  - caché de los listados públicos que se invalida al guardar (#299);
  - `GET /admin/users/` paginado y su página en la web (#303).
- **Web:**
  - el calendario del inicio se dibuja al acercarse a la pantalla (#304);
  - las fotos de Cloudinary se piden en WebP o AVIF y al ancho que se muestran, y la principal del detalle va con prioridad (#305);
  - Lighthouse en la CI toma la mediana de 3 corridas.

### Pruebas

- **Prueba del mapa (RF25, #301):** comprueba que el marcador queda en la latitud y la longitud del evento.
- **Cobertura** (`evidencias-v9`, más la web sobre el commit final):
  - backend: 1177 pruebas, 100 % con ramas;
  - web: 1003 pruebas, 100 % en las 4 métricas;
  - app: 2261 pruebas, 100 % en líneas y ramas;
  - e2e: 24 de 24 en Chromium, Firefox y WebKit.

### Despliegue

- **Migración:** `artists/0004_portafolio_multimedia`, que solo crea la tabla del portafolio.
- **Comprobar después:**
  - la raíz responde `"version": "1.6.0"`;
  - `/health/` responde 200 y el worker está vivo;
  - la web publicada carga las recomendaciones del inicio.

## [1.5.0] — 2026-11-30

La web y la app quedan iguales frente al mismo backend: las 52 funciones de la matriz de paridad están en los dos clientes o, por decisión, solo en uno (la administración, en la web). Incluye todo lo de la 1.4.1, que no llegó a desplegarse. **Hay cuatro migraciones** (ver Despliegue).

### Web

- **Subastas completas** (#254): crear, editar y cancelar mientras está en revisión, historial de pujas del servidor, y "Mis subastas" y "Mis pujas".
- **Administración:** aprobar o rechazar subastas en `/admin/auctions` (#233), registro de avisos (#268) y búsqueda de usuarios en el servidor (#271).
- **Cuenta:** cambio de contraseña en el perfil (#233), con el contrato común de la clave (NIST, de 8 a 128) y los tokens nuevos (#250).
- **Eventos:** editar y borrar el evento propio en revisión (#259), lista y calendario (#265), "Comprar entradas" solo con enlaces http(s) (#255) y leer el afiche con IA (#270).
- **Obras y músicos:** compartir obra (#233, #252), filtros del catálogo (#262), reseñas de músicos (#261), conteo de vistas de obras musicales (#269) y detalle de pedido (#266).
- Tokens visuales, marca y textos iguales a la app (#249).

### App

- **Cuenta:** el contrato común de registro y clave, y "Tengo un código" para restablecerla (#251).
- **Eventos:** crear con afiche y leerlo con IA (#272), comprar entradas (#263) y editar o borrar el evento propio en revisión (#293).
- **Subastas:** editar y cancelar mientras está en revisión (#267).
- **Músicos y artistas:** editar y borrar obras musicales (#260), registrar sus vistas (#294) y directorio de artistas (#257).
- Bandeja con todos los tipos de aviso, compartir obra, precio "$410.000" con el redondeo del backend y textos del glosario (#256, #258, #276).

### Backend

- **Avisos a seguidores** (#234), solo en la bandeja: obra o subasta aprobada de un artista que sigues, postores que no ganaron una subasta y bajada de precio de una obra en favoritos.
- `ticket_url` en los eventos (#235), contrato común de la cuenta (#236) y página para compartir obras (#238).
- **Seguridad** (#248): los hallazgos de severidad media de la auditoría. Los límites de intentos usan la IP real detrás del proxy de Railway (`NUM_PROXIES`, 1 por defecto; #253 y #264).

### Calidad

- Revisión de código de la web y de la app, sin cambiar el comportamiento: piezas compartidas y los mismos patrones de diseño en los dos clientes (#273 a #290).
- Las corridas de `develop` y `main` ya no se cancelan entre sí (#291).
- **Pruebas** (etiqueta `evidencias-v8`):
  - backend: 1121, con 100 % de cobertura con ramas;
  - web: 944, con 100 % en las 4 métricas;
  - app: 2212, con 100 % en líneas y ramas y sin omitidas;
  - e2e: 8 de 8 en Chromium y 24 de 24 en Chromium, Firefox y WebKit.

### Despliegue

- **Migraciones** (producción estaba en la 1.4.0):
  - `marketplace/0006` y `users/0003`, de la 1.4.1.
  - `events/0006_event_ticket_url`.
  - `marketplace/0007_ordenes_de_subasta_sin_plazo`: **cambia datos.** Las órdenes de subasta pendientes sin plazo que no son la orden de pago de una subasta se vuelven compras directas con plazo de 2 horas desde su creación, y la tarea de vencimiento las libera. Las que sí son de una subasta reciben 48 horas.
- **El worker espera a que `web` termine `migrate`.** Después del despliegue hay que revisar que el worker esté vivo.
- **Comprobar después:**
  - la raíz responde `"version": "1.5.0"`;
  - `/health/` responde 200;
  - el registro funciona con correo y consentimiento.
- **APK:** la `1.5.0+6` se genera en la CI de la app.

### Limpieza del repositorio

- **App:** se quitaron las 8 rutas que el backend no tiene (cambio de correo, sesiones activas, cancelar subasta, recomendaciones y estadísticas de IA, preferencias de avisos de eventos) y todo lo que solo existía para ellas: pantallas, proveedores, repositorios y pruebas.
- **App:** se quitaron las dependencias sin uso (`riverpod_annotation`, `flutter_svg`, `equatable`, `video_player`, `table_calendar`, `riverpod_generator`, `build_runner`) y los `.gitkeep` sobrantes.
- **App:** las capturas de diseño pasaron de `test/_preview/*_preview_test.dart` a `*_captura.dart`: ya no se descubren con `flutter test` y la suite queda sin pruebas omitidas.
- **Backend:** se quitó `httpx` de `requirements.txt` (nada lo usa; la IA usa `requests`).
- **Web:** se quitó la variable `VITE_AI_SERVICE_URL` (la IA vive dentro de Django).
- **Docs:** se borraron `backend-gaps.md` y `REVISION_RUTAS_FRONTEND.md` (obsoletos) y se aclaró que la app se distribuye como APK; la publicación en Google Play queda como trabajo futuro.

## [1.4.1] — 2026-11-30

Cierra lo que faltaba para que la política de privacidad diga la verdad y se pueda publicar en Google Play (#226). **Hay dos migraciones** (ver Despliegue).

### Privacidad y datos (cambia el comportamiento en producción)

- **Las cuentas y obras con ventas se eliminan de verdad.** Antes, eliminar la cuenta de quien vendió algo respondía 409 y la política ofrecía "desactivar".
  - La orden guarda una copia del título de la obra, del nombre artístico y del vendedor.
  - Las órdenes pagadas se conservan sin datos de contacto del vendedor; las pendientes sin pago iniciado se cancelan.
- **Si alguien está pagando la obra, el borrado responde 409 `payment_in_progress`** y no cambia nada, también en `/admin/`. Así no queda un cobro sin obra.
- **Plazos de conservación**, con una tarea diaria a las 3:30:
  - registros de actividad y de notificaciones: 1 año;
  - órdenes y pagos: 10 años desde su última actualización (art. 60 C. Co. y art. 28 Ley 962 de 2005).
- **Constancia de aceptación de la política:** el registro exige `accept_privacy_policy` y guarda la versión y la fecha. Las cuentas anteriores quedan sin constancia y siguen funcionando.
- **Política de privacidad v1.3** (30 de noviembre de 2026) en la web y en la app.

### Web y app

- El registro envía la aceptación de la política.
- Las órdenes muestran la copia de la obra aunque esta se haya eliminado.
- Se muestra el mensaje de pago en curso.
- **App:** se quitó el portafolio a medio hacer, que llamaba a `/artists/{id}/portfolio/`, un endpoint que no existe. Versión `1.4.1+5`.

### Pruebas

- Backend: **952 pruebas**, 100 % de cobertura con ramas.
- Web: **682 pruebas**, 100 % en las 4 métricas.
- App: **1997 pruebas**, 100 % en líneas y ramas. Además, los 90 generadores de capturas de `test/_preview`, que se omiten a propósito.

### Despliegue

- **Migraciones:**
  - `marketplace/0006_copia_de_obra_en_la_orden`: copia los datos de la obra en las órdenes existentes. Solo se puede revertir mientras no haya órdenes con la obra en NULL.
  - `users/0003_constancia_de_consentimiento`.
  - Los campos nuevos tienen `db_default`, así que el contenedor anterior sigue funcionando mientras dura el despliegue.
- **El worker espera a que `web` termine `migrate`** antes de arrancar Celery (`Backend/scripts/esperar_migraciones.sh`).
- **APK 1.4.0 de prueba:** registrarse desde ella falla con el mensaje "Actualiza la app para registrarte".
- **Web:** la guía para publicarla en Cloudflare Pages está en `docs/DESPLIEGUE_WEB.md`. Sigue sin publicar.

## [1.4.0] — 2026-11-29

Esta versión trae:
- cobertura del **100 %** en backend, web y app, sin ignores ni pruebas saltadas para esconder fallas;
- la política de privacidad v1.2, pública en la web y en la app;
- el borrado real de archivos y datos personales al eliminar la cuenta;
- "Mejorar descripción con IA" también en la app.

**Hay dos migraciones** (ver Despliegue).

### Privacidad y datos (cambia el comportamiento en producción)

- **Archivos que se borran del almacenamiento** (#223):
  - al eliminar o reemplazar avatares, fotos de perfil, imágenes de obras, audio y miniaturas de músicos, y afiches. Antes quedaban en Cloudinary con URL pública;
  - el borrado ocurre al confirmar la transacción y después de subir el reemplazo;
  - si el storage no confirma el borrado, queda un error en el log.
- **Afiches de eventos** (#223):
  - pasan a guardarse en `Event.flyer`; la API sigue entregando `image_url`;
  - `extract-from-flyer` ya no guarda archivos huérfanos;
  - los afiches anteriores se borran con su evento si ningún otro los usa, y su nombre se valida de forma estricta para que no se pueda borrar un archivo ajeno.
- **Audio de músicos** (#223): usa el storage de video de Cloudinary. Con el de imágenes, un mp3 no se podía subir.
- **Registro de notificaciones** (#223): al eliminar la cuenta se quitan el correo y el nombre de la persona.
- **Política de privacidad v1.2** (#223):
  - en la web: `/privacidad`, sin sesión, con ancla `#eliminar-cuenta`, y enlace desde el registro y el footer;
  - en la app: `/privacy-policy`, también sin sesión, con enlace accesible desde el registro;
  - cubre cómo eliminar la cuenta dentro y fuera de la app, qué se borra, qué se conserva y los terceros.

### Web

- **El botón "Mejorar descripción con IA" solo lo ve la dueña de la obra disponible** (#221). Antes lo veía cualquier usuario y fallaba con 403. Además, avisa cuando se usa la IA demasiadas veces seguidas (429).
- **Errores arreglados al llevar las pruebas al 100 %** (#219):
  - crear un evento o subir la foto de perfil dejaba errores sin manejar;
  - `ProtectedRoute` cerraba la sesión durante el render;
  - el estado del pago salía en mayúsculas en el panel de administración;
  - la columna "Orden" mostraba el id equivocado;
  - el checkout decía "carrito vacío" cuando fallaba la carga;
  - "Descubrir música" buscaba con el texto anterior;
  - un seguidor sin nombre salía en blanco.
- **Más liviana para Lighthouse** (#218, #220):
  - fuentes locales, código dividido en chunks y la agenda cargada de forma diferida;
  - preconexión a la API;
  - `robots.txt`;
  - ajustes de accesibilidad y SEO.

### App móvil

- **"Mejorar descripción con IA" en el detalle de la obra** (#222). Usa el mismo endpoint y los mismos mensajes que la web, y solo la ve la dueña. Se quitó el botón roto "Escribir con IA", que llamaba a endpoints inexistentes.
- **Conecta en Android 7.0** (#217): el certificado raíz ISRG Root X1 viene dentro de la app.
- **Errores arreglados** (#222):
  - carrito, favoritos y órdenes pisaban el estado de otra acción;
  - el registro perdía los errores de validación del primer envío;
  - editar perfil no se cerraba si fallaba la caché de la foto;
  - las reseñas no se refrescaban al cerrar la hoja;
  - el WebSocket de una subasta quedaba abierto al salir mientras conectaba;
  - un doble toque mandaba dos correos de verificación.
- **Obras inactivas (pendientes de moderación)** (#222): se muestran como "Inactiva", tienen su propio filtro y se pueden eliminar. Antes aparecían como "Disponible" y ofrecían subastarlas.
- Versión `1.4.0+4`.

### Pruebas y CI

- **Cifras de esta versión:**
  - backend: **894 pruebas**, con **100 %** de cobertura con ramas;
  - web: **674 pruebas**, con **100 %** en sentencias, ramas, funciones y líneas;
  - app: **2043 pruebas**, con **100 %** en líneas y ramas.
- **Sin parches:** no hay `v8 ignore`, `coverage:ignore` ni `ignore_for_file`, y se quitó el filtro de errores sin manejar de Vitest. Las únicas pruebas omitidas son las 90 de `narino_mobile/test/_preview`: generan capturas de pantalla y solo corren a mano, cuando se define la carpeta de salida (`previewSkip`). No prueban comportamiento ni cuentan para la cobertura.
- **Pruebas de la app más realistas:** usan la fuente real (Inter) y pantallas de 390x844 y 360x640.

### Despliegue

- **Migraciones nuevas:**
  - `events/0005_event_flyer`: agrega la columna;
  - `musicians/0002_audio_en_almacenamiento_de_video`: solo cambia el storage y no genera SQL.

  Railway ejecuta `migrate` al arrancar el proceso `web`. Mientras se despliega, el `worker` puede fallar unos segundos, hasta que exista la columna `flyer`.
- **Después de desplegar, verificar en producción:**
  - que un audio se sube y se borra;
  - que el borrado de un afiche responde bien (si no, aparece un error en el log de `utils.file_cleanup`).
- **Sigue igual:** la web todavía no está publicada en ningún hosting y la app no está en Google Play.

## [1.3.0] — 2026-11-28

Rediseño Carnaval en la web, app lista para Google Play y dos cambios de seguridad en el backend: el administrador ya no
puede dejarse sin acceso y el refresh token rota de verdad. Backend con 100 % de cobertura. **No hay migraciones.**

### Seguridad (cambia el comportamiento en producción)

- **El refresh token rota de verdad** (#214). `auth/token/refresh/` devuelve `{access, refresh}` y pone en lista negra el
  refresh usado; antes solo daba un `access` nuevo y el refresh nunca caducaba por uso. Rechaza a usuarios inactivos o
  eliminados y, si dos renovaciones llegan a la vez con el mismo refresh, solo una funciona (la otra recibe 400).
- **Un admin no puede quitarse el rol, suspenderse ni eliminarse** (#210): responde 400 `admin_self_change`. Tampoco se
  puede dejar el sistema sin ningún administrador activo (400 `last_admin`). Antes solo lo impedía la web.

### Backend

- Versión de la API en 1.3.0 (documentación OpenAPI y raíz `/` de la API, que decía 1.0.0).
- Cobertura con ramas al **100 %** (#212, #213): WebSocket de subastas, capa de IA y ramas sueltas. Se quitó un chequeo
  inalcanzable en `follow` de artistas, sin cambiar el comportamiento.
- Ajustes `e2e` y comando `seed_demo --confirmar` para las pruebas end-to-end (#209). Se niegan a correr contra Railway y
  no están en el Procfile ni en el Dockerfile.

### Web

- **Rediseño Carnaval** (#202, #203, #204): neutros, seis acentos, Inter y modo claro/oscuro del sistema (#202); cada
  sección con su color y precios en naranja (#203); paneles de admin, artista y comprador revisados con sesión iniciada,
  con el gráfico de ingresos que salía negro en oscuro corregido (#204).
- **Eliminar cuenta, cambiar roles, suspender y restaurar usuarios** desde la web, con diálogo de confirmación accesible
  (#207).
- Guarda el refresh rotado y hace una sola renovación a la vez; si falla, cierra la sesión (#214).

### App móvil

- **Lista para Google Play** (#205): identificador `uk.narinocultura.app`, firma de release con llave propia, ícono y
  pantalla de inicio de la marca, URL del backend por `--dart-define` y guía en `narino_mobile/docs/PUBLICACION.md`.
  Versión `1.3.0+3`.
- Las coordenadas de los eventos llegan como texto desde la API y rompían la agenda y el detalle: ahora se leen bien
  (#211).
- Las pruebas de integración ya no pueden tocar producción (#206).
- Pruebas que confirman que guarda el refresh rotado (#214); la app ya lo hacía desde el 2026-11-06.

### Pruebas y CI

- **e2e de la web con Playwright** (8 pruebas: registro, compra con Wompi simulado, subasta en vivo y eventos) y
  Lighthouse como aviso, contra un backend local (#209).
- Script de rendimiento `tools/rendimiento/medir_api.py` (#208): en producción, con 300 GET públicos y
  5 a la vez, p95 de 383 ms y 0 % de errores.
- Cifras de esta versión: backend **838 pruebas** y **100 %** de cobertura con ramas; web **130 pruebas** y 8 e2e; app
  **429 pruebas**.

### Despliegue

- **Sin migraciones nuevas** desde v1.2.0 (`makemigrations --check` sin cambios). Railway ejecuta `migrate` al arrancar,
  así que no hace falta ningún paso manual.
- **Solo el backend está desplegado** (Railway, desde `main`). La web todavía no está publicada en ningún hosting y la
  app no está en Google Play: solo hay APK de prueba.
- **Sesiones abiertas (#214):** los refresh emitidos antes del despliegue siguen sirviendo y rotan sin error. Desde la
  primera renovación cada sesión recibe un refresh nuevo y el anterior queda en lista negra.
  - La app guarda el refresh rotado desde el 2026-11-06, así que los APK de prueba 1.2.0 y 1.3.0 no pierden la sesión.
    Un APK compilado antes de esa fecha la pierde en la segunda renovación: hay que iniciar sesión otra vez o instalar
    el APK 1.3.0.
  - La web se publicará ya con 1.3.0, que guarda el refresh rotado. Una web anterior a 1.3.0 corriendo en local contra
    producción pierde la sesión en la segunda renovación.

## [1.2.0] — 2026-11-21

Primera versión que llega a producción por una rama `release/*` de Git Flow. Integra la app móvil y la limpieza de la web
en el repositorio principal, completa funcionalidades que el backend ya ofrecía y arregla las compras directas.

### Backend

- **Las reservas de compra directa vencen** (#198). Al hacer checkout las obras quedan reservadas solo durante
  `DIRECT_ORDER_PAYMENT_HOURS` (2 h). Una tarea de Celery Beat cada 5 minutos las devuelve al catálogo si no se pagó.
  Antes quedaban reservadas para siempre. Las compras pendientes que ya existían reciben plazo con la migración
  `marketplace.0005`.
- **Correo al artista cuando vende**, con sus obras y lo que le corresponde (#198).
- **Pago y comprobante de Wompi en las órdenes**: campo `payment` (#198).
- **Recordatorio a los inscritos 24 h antes de cada evento** (RF33, #190). Llega por la bandeja y por correo, una sola
  vez.
- **El historial de ventas se conserva** si el comprador elimina su cuenta (#186). La orden guarda su nombre y su
  correo (migración `marketplace.0004`).
- **Búsqueda de artistas** (`?search=`), **filtros por día en eventos** (`start_date__gte`/`__lte`, hora de Colombia) y
  **filtros y fecha de registro en el admin de usuarios** (#188).
- La cobertura mínima de IA mide los archivos nuevos de la v1.1.0 (#195).

### Web

- Limpieza completa (#178): 0 errores de TypeScript y de lint, tests en verde y contratos de la API corregidos.
- Las carpetas `pages/auth` y `pages/home` se renombraron a minúsculas (#187). El build fallaba en Linux.
- **Búsqueda de artistas en el servidor** y **bandeja de notificaciones** con contador en la campana (#196).
- **Favoritos**: guardar obras y página «Mis favoritos» (#197).
- **Quitar obras del carrito**, **plazo de pago y comprobante en Mis pedidos**, e **inscripción a eventos** con
  «Ya estás inscrito» y cancelar (#199).

### App móvil

- La app Flutter `narino_mobile/` entra al repositorio principal (#179), con el rediseño Carnaval completo.
- CI propio: análisis, tests y APK de prueba descargable en cada PR (#189).

### Integración continua y flujo de trabajo

- Git Flow con `develop`, `feature/*`, `release/*` y `hotfix/*` (#183).
- CI de la web (#187) y de la app (#189), además del backend.

## [1.1.0] — 2026-11-20

- **La IA corre dentro de Django** (#191). Usa Gemini y Groq por REST, con respaldo por reglas; se eliminó el
  microservicio aparte. El chat responde siempre, en texto plano y en alrededor de un segundo (#192).
- Los afiches de eventos se pueden subir como archivo y la IA tiene límites de uso por minuto (#193).

## [1.0.1] — 2026-11-20

- **Hotfix**: seis errores 500 (#182) al borrar cuentas, obras o usuarios con ventas, en el webhook de Wompi con
  referencias ajenas, con fechas imposibles en afiches y en la popularidad de músicos sin obras.
- El panel `/admin/` de producción vuelve a funcionar: faltaba `collectstatic` (#180).
- El CI exige cobertura del 95 % con ramas y del 90 % en cada módulo crítico (#180).

[1.4.1]: https://github.com/JohanDsito/NARINO_CULTURA/compare/v1.4.0...v1.4.1
[1.4.0]: https://github.com/JohanDsito/NARINO_CULTURA/compare/v1.3.0...v1.4.0
[1.3.0]: https://github.com/JohanDsito/NARINO_CULTURA/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/JohanDsito/NARINO_CULTURA/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/JohanDsito/NARINO_CULTURA/compare/v1.0.1...v1.1.0
[1.0.1]: https://github.com/JohanDsito/NARINO_CULTURA/releases/tag/v1.0.1
