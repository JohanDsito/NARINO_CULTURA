# Glosario de estados

Una sola etiqueta por valor del backend, la misma en la web y en la app. Cada cliente tiene una prueba que compara su código con
estas tablas (web: `Front/Narino_Front/src/constants/glosario.test.ts`).

El **plural** es el que se usa en las pestañas y los filtros.

| Objeto | Valor | Etiqueta | Plural |
|---|---|---|---|
| Obra | DISPONIBLE | Disponible | Disponibles |
| Obra | EN_SUBASTA | En subasta | En subasta |
| Obra | VENDIDA | Vendida | Vendidas |
| Obra | INACTIVA | Inactiva | Inactivas |
| Subasta | PENDIENTE | En revisión | En revisión |
| Subasta | ACTIVA | En curso | En curso |
| Subasta | CERRADA | Finalizada | Finalizadas |
| Subasta | CANCELADA | Cancelada | Canceladas |
| Pedido | PENDIENTE | Pendiente | Pendientes |
| Pedido | PAGADO | Pagado | Pagados |
| Pedido | CANCELADO | Cancelado | Cancelados |
| Pedido | REEMBOLSADO | Reembolsado | Reembolsados |
| Liquidación | RETENIDA | Retenida | Retenidas |
| Liquidación | PENDIENTE | Por pagar | Por pagar |
| Liquidación | PAGADA | Pagada | Pagadas |
| Liquidación | ANULADA | Anulada | Anuladas |
| Envío | POR_DESPACHAR | Por despachar | Por despachar |
| Envío | ENVIADO | Enviado | Enviados |
| Envío | LISTO_PARA_RECOGER | Listo para recoger | Listos para recoger |
| Envío | ENTREGADO | Entregado | Entregados |
| Envío | EN_RECLAMO | En reclamo | En reclamo |
| Envío | CANCELADO | Cancelado | Cancelados |
| Rol | ARTISTA | Artista | — |
| Rol | COMPRADOR | Comprador | — |
| Rol | GESTOR_CULTURAL | Gestor cultural | — |
| Rol | ADMINISTRADOR | Administrador | — |
| Recomendación | FOLLOWED_ARTIST | Artista que sigues | — |
| Recomendación | CATEGORY | Por tus categorías | — |
| Recomendación | POPULAR | Popular esta semana | — |
| Recomendación | EVENT_TYPE | Por tus eventos | — |
| Recomendación | UPCOMING | Próximamente | — |
| Recomendación | FOLLOWED_MUSICIAN | Músico que sigues | — |
| Recomendación | GENRE | Por tus géneros | — |
| Recomendación | NEW | Nuevo | — |
| Recomendación | MOST_FOLLOWED | Lo más seguido | — |
| Perfil | INDIVIDUAL | Creador individual | — |
| Perfil | TALLER | Taller o agrupación | — |

## Notas

- El backend no tiene estado de obra PENDIENTE. Las obras que espera la moderación del administrador están INACTIVAS.
- La pastilla «EN VIVO» de la app es decorativa y se conserva.
- **«Creadores»** es la pestaña de la barra (web y app) que reúne **Artistas | Músicos** (V-0036). Antes se llamaba
  «Artistas», como su primera pestaña interna. Las rutas siguen siendo `/artists` y `/musicians`. El pie de la web y el
  atajo del catálogo de la app siguen diciendo «Artistas» porque llevan a esa pestaña interna.
- **«Fotos y videos»** es el portafolio multimedia del artista (#70): imágenes y videos con título y descripción, que
  no están a la venta. Se llama igual en la web y en la app. No se usa «Galería» (ya son las imágenes de una obra y la
  galería del teléfono) ni «Portafolio» (en la web es la pestaña de las obras del perfil). Tipos: IMAGEN se muestra
  como «Foto» y VIDEO como «Video».
- Recomendación: el motivo que acompaña cada obra o evento recomendado (RF31). Un motivo que el cliente no conoce se muestra como «Recomendado».
- Perfil: el tipo de perfil del artista (RF41). Un «Taller o agrupación» lista a sus **colaboradores**, cada uno con su
  oficio y, si tiene perfil, con el enlace a él. Un tipo que el cliente no conoce se muestra como «Creador individual».
- **«Oficios y servicios»** (RF42): lo que el creador ofrece además de su disciplina, como «Talla en madera» o
  «Costura de trajes». Se ven como etiquetas en el perfil y el directorio los encuentra al buscar.
- **«Respaldo de Corpocarnaval»** (RF43): la insignia que solo un administrador pone o quita. Se escribe igual en la
  insignia y en el botón del administrador («Marcar respaldo» / «Quitar respaldo»).
- **«Contacto profesional»** (RF44): el correo y el teléfono que el artista publica en su perfil, distintos de los de
  su cuenta.
- **Pagos a los artistas** (#480). El comprador le paga todo a la plataforma, y la plataforma le transfiere a cada
  artista lo suyo:
  - **«Datos de pago»:** el titular, el documento y la cuenta bancaria o el Nequi del artista. Fuera de su
    formulario, la cuenta se muestra enmascarada («•••• 1234»).
  - **«Mis pagos»:** la página del artista con sus liquidaciones, lo que falta por pagarle y lo ya pagado.
  - **«Pagos a artistas»:** la página del administrador para registrar cada transferencia (fecha y referencia).
  - Una **liquidación** es lo de un artista en una orden pagada: el valor bruto, la comisión de la plataforma y el
    neto que se le transfiere. Si el pago se reembolsa antes de transferirle, queda «Anulada». Al marcarla pagada,
    el artista recibe el aviso «Te pagamos una venta».
- **La entrega de las compras** (V-0037, RF45 y RF47):
  - **«Envíos»:** la sección del perfil artístico con el municipio de origen, la tarifa de cada zona («Gratis» o «No
    envío a esta zona»), si deja recoger en persona (el punto y el horario) y el plazo de despacho en días hábiles.
  - **«Mis direcciones»:** las direcciones del comprador, con una predeterminada.
  - **Formas de entrega:** «Envío por transportadora» y «Recoger en persona».
  - Un **envío** es lo de un artista en una orden: la forma de entrega, la copia de la dirección y su estado. El
    estado del **pago** de la orden («Pedido») no se mezcla con el de la **entrega** («Envío»).
  - La **liquidación** nace «Retenida» y queda «Por pagar» cuando la obra se entregó y pasaron 5 días hábiles sin
    reclamo. El valor del backend sigue siendo PENDIENTE, para que una app vieja no reciba un estado desconocido.
  - Un estado de envío que el cliente no conoce se muestra con el valor tal cual, sin romper la pantalla.
- **«Mantén tu perfil al día»** (RF40): el aviso que llega cuando el perfil lleva 30 días sin novedades. En la lista
  de avisos su tipo se llama «Recordatorio de perfil».

## Textos de la entrega

Los textos de la entrega de las compras (V-0037), iguales en la web y en la app.

- `envios`: «Envíos»
- `misDirecciones`: «Mis direcciones»
- `envioTransportadora`: «Envío por transportadora»
- `recogerEnPersona`: «Recoger en persona»
- `gratis`: «Gratis»
- `noEnvioAEstaZona`: «No envío a esta zona»
- `plazoDeDespacho`: «Plazo de despacho»
- `eligeComoRecibir`: «Elige cómo recibir tu obra»
- `marcarEnviada`: «Marcar como enviada»
- `listaParaRecoger`: «Lista para recoger»
- `confirmarEntrega`: «Confirmar entrega»
- `recibiMiObra`: «Recibí mi obra»
- `codigoDeEntrega`: «Código de entrega»
- `completarDatosParaVender`: «Completa tus datos para vender»
- `obraDePrueba`: «Obra de prueba del piloto: no se entrega nada.»

## Zonas de envío

La zona de un envío por transportadora (`Zone` del backend): compara el municipio de la dirección con el de origen del
artista. La misma etiqueta en el backend, la web (`ZONE_LABELS`) y la app (`TextosEntrega.zona`).

- `LOCAL`: «Mismo municipio del artista»
- `DEPARTAMENTO`: «Resto del departamento»
- `NACIONAL`: «Resto de Colombia»

## Textos de los reclamos

Los textos de «Tengo un problema» (V-0037, F, RF46): el reclamo, la cancelación antes del despacho, el retracto y el
reembolso. Iguales en la web y en la app.

- `tengoUnProblema`: «Tengo un problema»
- `aceptarCancelacion`: «Aceptar la cancelación»
- `direccionDeDevolucion`: «Dirección de devolución»
- `recibiLaDevolucion`: «Recibí la devolución»
- `cuentaDelReembolso`: «Cuenta para el reembolso»
- `reclamos`: «Reclamos»

## Textos del pago de subastas

El pago de la subasta (#508): recordatorios, la oferta al segundo mejor postor y el bloqueo de pujas por no pagar.
La web los compara con `src/constants/textos-subasta.ts`, la app con `Glosario` y el backend con su mensaje de puja
bloqueada y la regla del aviso de ganador.

- `reglaDePago`: «Si ganas, tienes 48 horas para pagar. Si no pagas dos subastas ganadas, se bloquean tus pujas.»
- `pujasBloqueadas`: «No puedes pujar: tienes dos subastas ganadas sin pagar. Escribe al equipo de Nariño Cultura para habilitarte.»
- `ofertaPorTuPuja`: «Oferta por tu puja»
- `noMeInteresa`: «No me interesa»
- `rechazarOfertaTitulo`: «¿Rechazar la oferta?»
- `rechazarOfertaTexto`: «La obra vuelve al catálogo y no se te volverá a ofrecer.»
- `ofertaRechazada`: «Rechazaste la oferta.»
- `etiquetaPujasBloqueadas`: «Pujas bloqueadas»
- `habilitarPujas`: «Habilitar pujas»
- `pujasHabilitadas`: «Pujas habilitadas.»

Tipos de aviso nuevos: `AUCTION_PAYMENT_REMINDER` «Recordatorio de pago», `AUCTION_SECOND_OFFER` «Oferta de subasta»,
`AUCTION_NOT_PAID` «Subasta sin pagar», `AUCTION_PAYMENT_DECLINED` «Pago rechazado» y `BIDS_BLOCKED` «Pujas bloqueadas».

Tipo de aviso de V-0035: `CONTACTO_PUBLICO` «Contacto público». Llega una vez, con la migración que pasa el contacto
de los perfiles a la cuenta, y lleva a editar el perfil.

## Textos del perfil y el contacto

Los textos del perfil de todos los roles (#512). Aparecen en:
- el menú de la cuenta, en la web;
- «Contacto y redes», que es solo del gestor cultural y del artista (#518). Está en «Mi perfil» en la web y en
  «Editar perfil» en la app;
- el perfil musical;
- el organizador de un evento.

Desde V-0035, el teléfono y los enlaces se escriben solo en «Contacto y redes». Los perfiles artístico y musical ya no
los repiten, y no se publica ningún correo.

La web los compara con `src/constants/textos-perfil.ts` y la app con `Glosario`. Los enlaces aceptan la dirección
completa o `@usuario` (en Instagram, Facebook, TikTok y YouTube) y se guardan con `https://`. No pasan de `enlace`
caracteres (tabla de límites).

- `miPerfil`: «Mi perfil»
- `contactoYRedes`: «Contacto y redes»
- `ayudaRedes`: «Pega el enlace o escribe tu @usuario.»
- `sitioWeb`: «Sitio web»
- `telefonoOpcional`: «Teléfono (opcional)»
- `mostrarContactoPublico`: «Mostrar mi contacto y mis enlaces en público»
- `ayudaContactoPublico`: «Encendido, se ven en tu perfil público y junto a los eventos que organizas, con tu teléfono si lo diste. Apagado, nadie los ve.»
- `contactoEnLaCuenta`: «Tu teléfono y tus enlaces se escriben una sola vez, en «Contacto y redes». Se ven en tu perfil público solo si lo activas.»
- `revisaElEnlace`: «Revisa el enlace»
- `contactoGuardado`: «Contacto y redes guardados.»
- `perfilMusical`: «Perfil musical»
- `enlacesMusica`: «Plataformas de música»
- `organiza`: «Organiza»

## Textos de la cuenta

Restablecer la contraseña y verificar el correo (#483). Para la persona, lo que llega por correo es un **enlace** o un
**código**: ningún texto visible dice «token». La web los compara con `src/constants/textos-cuenta.ts`, la app con
`Glosario` y el backend con su mensaje de enlace vencido.

- `tituloConEnlace`: «Define tu nueva contraseña»
- `tituloSinEnlace`: «Restablecer contraseña»
- `descripcionSinEnlace`: «Escribe el código que te llegó al correo y define tu nueva contraseña.»
- `campoCodigo`: «Código del correo»
- `codigoObligatorio`: «Escribe el código que te llegó al correo.»
- `verificandoCorreo`: «Verificando tu correo…»
- `sinEnlaceDeVerificacion`: «No se encontró el enlace de verificación.»
- `enlaceInvalido`: «El enlace o el código no es válido o ya venció. Pide uno nuevo.»
