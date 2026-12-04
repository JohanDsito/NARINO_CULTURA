import 'bloque_legal.dart';
import 'seccion_legal.dart';

/// Los Términos y condiciones (V-0037, G), con el mismo texto de la web
/// (`Front/Narino_Front/src/pages/terms/terminos.json`): una prueba los compara. La versión es TERMS_VERSION del
/// backend, la que se guarda al aceptarlos. `{comision}` se reemplaza por el porcentaje que dice `GET /legal/`.
const kTerminosVersion = '1.0';
const kTerminosFecha = '4 de diciembre de 2026';
const kComision = '{comision}';

/// Con una comisión de 0, el texto que la nombra se cambia entero por este: descontar un 0 % no se entiende.
const kComisionCero =
    'Hoy no cobramos comisión: el artista recibe el precio completo de la obra y lo que cobra de envío. Si eso cambia, avisamos a los artistas antes y aplica solo a las ventas posteriores.';

/// El texto con la comisión de hoy (`"2.5"`): con 0, [kComisionCero]; sin la comisión todavía (`null`), «…», sin
/// inventar una cifra.
String conComision(String texto, String? comision) {
  if (!texto.contains(kComision)) return texto;
  if (comision != null && double.tryParse(comision) == 0) return kComisionCero;
  return texto.replaceAll(kComision, comision?.replaceAll('.', ',') ?? '…');
}

const kTerminosIntro =
    'Estos términos explican cómo funciona comprar y vender en Nariño Cultura. Al crear tu cuenta aceptas la versión vigente y, si los cambiamos, te pedimos aceptar la nueva antes de comprar o vender. Guardamos cuál aceptaste y cuándo.';

const kTerminos = <SeccionLegal>[
  SeccionLegal(
    id: 'que-es',
    titulo: 'Qué es Nariño Cultura',
    bloques: [
      BloqueLegal(
        parrafo:
            'Una plataforma para conocer, comprar y subastar obras de artistas de Nariño. La hace un equipo de estudiantes de Ingeniería de Software de la Universidad Cooperativa de Colombia, sede Pasto, como trabajo de grado.',
      ),
    ],
  ),
  SeccionLegal(
    id: 'quien-vende',
    titulo: 'Quién vende y qué hace la plataforma',
    bloques: [
      BloqueLegal(
        vinetas: [
          'Cada obra la vende su artista: la publica, fija su precio y su envío, y la despacha o la entrega.',
          'Guardamos la identificación de cada artista y te la damos si necesitas presentar una queja.',
        ],
      ),
      BloqueLegal(
        subtitulo: 'La plataforma intermedia',
        vinetas: [
          'Muestra las obras.',
          'Cobra el pago por medio de Wompi.',
          'Guarda el dinero hasta que recibes la obra.',
          'Le transfiere al artista lo que le corresponde.',
          'Atiende los reclamos.',
        ],
      ),
      BloqueLegal(
        subtitulo: 'La comisión',
        parrafo:
            'Hoy la comisión es de {comision} % del precio de la obra; el envío no paga comisión. Se descuenta de lo que recibe el artista: a ti, como comprador, no se te cobra. Si cambia, se avisa a los artistas antes y aplica solo a las ventas posteriores.',
      ),
    ],
  ),
  SeccionLegal(
    id: 'cuenta',
    titulo: 'Tu cuenta',
    bloques: [
      BloqueLegal(
        vinetas: [
          'Usa datos verdaderos y cuida tu contraseña: lo que se haga con tu cuenta es tu responsabilidad.',
          'Puedes eliminar tu cuenta cuando quieras, salvo si tienes algo por cerrar: ventas o compras sin entregar, un pago en curso, un reclamo abierto, una subasta activa o que vas ganando, o una subasta ganada sin pagar. Te decimos qué te falta cerrar.',
        ],
      ),
    ],
  ),
  SeccionLegal(
    id: 'precios',
    titulo: 'Precios, envío y pago',
    bloques: [
      BloqueLegal(
        vinetas: [
          'Los precios están en pesos colombianos. Antes de pagar ves el precio de cada obra, el envío de cada artista según la forma de entrega que elijas, el plazo de despacho y el total. Ese total es lo que pagas.',
          'El pago lo procesa Wompi (tarjeta, PSE, Nequi u otros medios que ofrezca). La plataforma no guarda los datos de tu tarjeta.',
          'Al ir a pagar, las obras quedan reservadas para ti 2 horas. Si no pagas en ese tiempo, vuelven al catálogo.',
          'Si el precio o el envío cambian antes de pagar, te mostramos el total nuevo para que decidas.',
        ],
      ),
    ],
  ),
  SeccionLegal(
    id: 'entrega',
    titulo: 'Despacho y entrega',
    bloques: [
      BloqueLegal(
        vinetas: [
          'Cada artista despacha en el plazo que muestra al comprar, de 1 a 10 días hábiles después del pago.',
          'Por transportadora: cuando el artista la envía, te avisamos con la transportadora, la guía y el enlace de seguimiento. Al recibirla, confirma con «Recibí mi obra». Si no lo haces, a los 7 días de enviada la damos por entregada.',
          'Si la damos por entregada y no te llegó, usa «Tengo un problema» → «No ha llegado» dentro de los 5 días hábiles siguientes.',
          'Recoger en persona: te avisamos cuando esté lista, con el lugar y el horario. Al recogerla, le das al artista tu código de entrega; así queda registrada la entrega.',
          'Si el artista se atrasa, te avisamos y la administración le hace seguimiento.',
        ],
      ),
    ],
  ),
  SeccionLegal(
    id: 'retracto',
    titulo: 'Derecho de retracto',
    bloques: [
      BloqueLegal(
        vinetas: [
          'Tienes 5 días hábiles después de recibir la obra para devolverla sin dar razones, como lo dice la Ley 1480 de 2011 (art. 47). Lo pides con «Tengo un problema» → «Quiero devolverla».',
          'No aplica a las obras hechas por encargo, según lo que pediste.',
        ],
      ),
      BloqueLegal(
        subtitulo: 'La devolución',
        vinetas: [
          'La obra debe volver en el estado en que la recibiste.',
          'El envío de la devolución lo pagas tú, como dice la ley.',
          'Te damos la dirección que el artista indique para enviarla.',
          'Te devolvemos todo lo que pagaste, incluido el envío, cuando el artista confirma que recibió la obra, y nunca más de 30 días calendario después de que lo pediste.',
        ],
      ),
    ],
  ),
  SeccionLegal(
    id: 'garantia',
    titulo: 'Garantía',
    bloques: [
      BloqueLegal(
        parrafo:
            'El artista responde por que la obra sea la que publicó y llegue como la describió. Si llega dañada o no corresponde a la descripción, repórtalo con «Tengo un problema» dentro de los 5 días hábiles siguientes a la entrega. Después de ese plazo, la obra tiene la garantía legal: si el artista no indica otra, es de un año desde la entrega. Escríbenos a narinocultura@gmail.com y lo resolvemos con el artista.',
      ),
    ],
  ),
  SeccionLegal(
    id: 'problemas',
    titulo: 'Problemas con un pedido y reembolsos',
    bloques: [
      BloqueLegal(
        parrafo:
            'Desde que pagas hasta 5 días hábiles después de la entrega puedes usar «Tengo un problema» en tu orden. Los motivos son:',
        vinetas: ['No ha llegado.', 'Llegó dañada.', 'No corresponde a la descripción.', 'Quiero devolverla.'],
      ),
      BloqueLegal(
        vinetas: [
          'Cuéntanos qué pasó y adjunta fotos si quieres. Mientras lo revisamos, el pago al artista queda retenido.',
          'La administración revisa el caso y les avisa a los dos la decisión y su razón.',
          'Si es a tu favor, te devolvemos el dinero por el mismo medio cuando se pueda, o por transferencia a la cuenta que nos indiques, y te enviamos la referencia.',
          'Si es a favor del artista, su pago sigue su curso.',
        ],
      ),
    ],
  ),
  SeccionLegal(
    id: 'cancelar',
    titulo: 'Cancelar antes del despacho',
    bloques: [
      BloqueLegal(
        vinetas: [
          'Mientras tu pedido esté «Por despachar», puedes pedir cancelarlo.',
          'Si el artista ya pasó su plazo de despacho, se cancela de una vez.',
          'Si no, el artista la acepta o la administración decide.',
          'Al cancelarse, te devolvemos lo que pagaste.',
        ],
      ),
    ],
  ),
  SeccionLegal(
    id: 'subastas',
    titulo: 'Subastas',
    bloques: [
      BloqueLegal(
        vinetas: [
          'Antes de salir en vivo, la administración revisa cada subasta.',
          'Pujar es un compromiso de compra. Si ganas, tienes 48 horas para pagar la puja ganadora más el envío que elijas; si no pagas a tiempo, la obra se le puede ofrecer una vez al segundo mejor postor.',
          'Si no pagas dos subastas ganadas, se bloquean tus pujas. Para habilitarlas, escribe al equipo de Nariño Cultura.',
        ],
      ),
    ],
  ),
  SeccionLegal(
    id: 'si-vendes',
    titulo: 'Si vendes',
    bloques: [
      BloqueLegal(
        vinetas: [
          'Para vender necesitas tus datos de pago y tus envíos. Los datos de pago dicen a dónde te transferimos. Los envíos dicen cómo entregas y cuánto cobras.',
          'Despachas en el plazo que fijaste, marcas la obra como enviada (con la guía) o como lista para recoger, y la empacas para que llegue bien.',
          'Lo que te corresponde de cada venta (el precio, menos la comisión, más el envío que cobraste) queda retenido hasta 5 días hábiles después de la entrega, o mientras haya un reclamo abierto. Después te lo transferimos. En «Mis pagos» ves cada venta, la comisión y cuándo te pagamos.',
          'Hoy la comisión es de {comision} % del precio de la obra; el envío no paga comisión. Si cambia, te avisamos antes y aplica solo a las ventas posteriores.',
          'Ves la dirección y el teléfono del comprador solo mientras preparas y entregas su pedido. Úsalos solo para eso.',
          'Para una devolución por retracto le damos al comprador la dirección que nos indiques. Si un comprador necesita presentar una queja, le damos solo la identificación que exige la ley: tu nombre o razón social, tu documento y un dato de contacto.',
        ],
      ),
    ],
  ),
  SeccionLegal(
    id: 'conducta',
    titulo: 'Conducta y contenido',
    bloques: [
      BloqueLegal(vinetas: ['Publica solo obras tuyas, con fotos y descripciones fieles.']),
      BloqueLegal(
        subtitulo: 'No se permite',
        vinetas: [
          'Contenido ofensivo o ilegal.',
          'Suplantar a otra persona.',
          'Pujar sin intención de pagar.',
          'Usar la plataforma para engañar a otros.',
        ],
      ),
      BloqueLegal(
        parrafo:
            'La administración puede rechazar una obra o una subasta, y suspender una cuenta que incumpla estas reglas. Te avisamos la razón.',
      ),
    ],
  ),
  SeccionLegal(
    id: 'datos',
    titulo: 'Tus datos',
    bloques: [BloqueLegal(parrafo: 'Cómo tratamos tus datos personales está en la Política de privacidad.')],
  ),
  SeccionLegal(
    id: 'cambios',
    titulo: 'Cambios a estos términos',
    bloques: [
      BloqueLegal(
        parrafo:
            'Si los cambiamos, publicamos una versión nueva con su fecha y te pedimos aceptarla antes de comprar o vender. Las compras ya hechas se rigen por la versión que aceptaste al pagarlas.',
      ),
    ],
  ),
  SeccionLegal(
    id: 'contacto',
    titulo: 'Contacto y ley aplicable',
    bloques: [
      BloqueLegal(
        vinetas: [
          'Escríbenos a narinocultura@gmail.com.',
          'Estos términos se rigen por las leyes de Colombia.',
          'Si no quedas conforme con nuestra respuesta, puedes acudir a la Superintendencia de Industria y Comercio.',
        ],
      ),
    ],
  ),
];
