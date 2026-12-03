/**
 * Texto de la política de privacidad (v1.6). Debe coincidir con el de la app móvil, con PRIVACY_POLICY_VERSION del
 * backend (la versión que se guarda al registrarse) y con PUBLICACION_PLAY/politica_privacidad.html.
 *
 * Historial:
 * - 1.6 (3 dic 2026): solo el gestor cultural y el artista agregan contacto y redes; los demás roles no (#518).
 *   Las medidas de seguridad y los terceros, sin detalles técnicos de la configuración (#520).
 * - 1.5 (3 dic 2026): contacto y redes de la cuenta de cualquier rol, y cuándo se muestran en público (#512).
 * - 1.4 (1 dic 2026): aclara el envío de contenido a proveedores de IA y el tratamiento según el plan del
 *   proveedor; datos de pago y liquidaciones de los artistas (#480); correo de contacto definitivo.
 * - 1.3 (30 nov 2026): plazos de conservación (órdenes y pagos hasta 10 años; registros 1 año), las cuentas con
 *   ventas se pueden eliminar, constancia de aceptación al registrarse, YouTube, OpenStreetMap y Google Fonts.
 * - 1.2 (28 nov 2026): primera versión publicada con los terceros, la eliminación de cuenta y el contacto.
 */
export const PRIVACY_VERSION = '1.6'
export const PRIVACY_DATE = '3 de diciembre de 2026'
// El mismo de la app (`kCorreoPrivacidad`)
export const PRIVACY_EMAIL = 'narinocultura@gmail.com'

export interface PolicyBlock {
  /** Subtítulo opcional dentro de la sección */
  subtitle?: string
  paragraph?: string
  bullets?: string[]
}

export interface PolicySectionContent {
  id: string
  title: string
  blocks: PolicyBlock[]
}

export const PRIVACY_HIGHLIGHTS = [
  'La Plataforma NO vende ni alquila datos personales.',
  'Los pagos los procesa Wompi. La Plataforma NO almacena datos de tarjetas.',
  'Las funciones de IA envían el contenido necesario a proveedores externos; evita incluir datos sensibles.',
  'El ejercicio de tus derechos no tiene ningún costo.',
  'Puedes eliminar tu cuenta desde la app o la web (ver sección 10).',
]

export const PRIVACY_SECTIONS: PolicySectionContent[] = [
  {
    id: 's1',
    title: 'Responsable del Tratamiento',
    blocks: [
      {
        paragraph:
          'El responsable del tratamiento es el equipo de desarrollo del proyecto Nariño Cultura, conformado por estudiantes del programa de Ingeniería de Software de la Universidad Cooperativa de Colombia, sede San Juan de Pasto, Nariño.',
      },
      {
        bullets: [
          'Proyecto: Nariño Cultura',
          'Institución: Universidad Cooperativa de Colombia — Sede Pasto',
          `Correo de contacto: ${PRIVACY_EMAIL}`,
          'Dirección: Calle 11 # 6-08, San Juan de Pasto, Nariño, Colombia',
        ],
      },
    ],
  },
  {
    id: 's2',
    title: 'Marco Legal Aplicable',
    blocks: [
      {
        bullets: [
          'Ley 1581 de 2012 — Ley Estatutaria de Protección de Datos Personales.',
          'Decreto 1377 de 2013 — Reglamenta parcialmente la Ley 1581 de 2012 (hoy compilado en el Decreto 1074 de 2015, Decreto Único Reglamentario del Sector Comercio).',
          'Ley 1266 de 2008 — Disposiciones generales sobre Hábeas Data.',
          'Ley 1480 de 2011 — Estatuto del Consumidor (conservación de los soportes de compra).',
          'Circular Única de la SIC — Instrucciones sobre tratamiento de información personal.',
        ],
      },
    ],
  },
  {
    id: 's3',
    title: 'Autorización para el Tratamiento',
    blocks: [
      {
        paragraph:
          'El consentimiento expreso se recoge mediante una casilla obligatoria en el formulario de registro, y el servidor no crea la cuenta si no recibe esa aceptación. Al registrarte se guardan la versión de la política que aceptaste y la fecha y hora de la aceptación, mientras tu cuenta exista. Las cuentas creadas antes de que se guardara este registro, o por un administrador, no lo tienen.',
      },
    ],
  },
  {
    id: 's4',
    title: 'Datos Recolectados y Finalidades',
    blocks: [
      {
        subtitle: 'Datos de Identificación (todos los usuarios)',
        bullets: [
          'Nombre completo y nombre artístico: identificación dentro de la Plataforma.',
          'Correo electrónico: gestión de cuenta y notificaciones.',
          'Contraseña: para que solo tú entres a tu cuenta. Se guarda protegida y nadie puede verla.',
          'Teléfono (opcional): contacto en transacciones. Si eres gestor cultural o artista, solo se muestra en público si enciendes «Mostrar mi contacto y mis enlaces en público»; si eres comprador o administrador, no se muestra en público.',
          'Contacto y redes (opcional): sitio web, Instagram, Facebook, TikTok y YouTube. Solo los agregan el gestor cultural y el artista, que son quienes los publican: se guardan en tu cuenta y solo se muestran en público si enciendes «Mostrar mi contacto y mis enlaces en público», que está apagado por defecto, junto a los eventos que organizas y con tu teléfono si lo diste. El comprador y el administrador no los agregan, y si tu cuenta pasa a uno de esos roles, se borran. Los artistas y músicos muestran además los enlaces y el contacto de su perfil artístico o musical, que ya son públicos.',
        ],
      },
      {
        subtitle: 'Datos del Perfil Artístico (artistas)',
        bullets: [
          'Fotografía de perfil y obras: exhibición pública en catálogo.',
          'Biografía y trayectoria: presentación al público.',
          'Disciplina y técnicas: categorización en el catálogo.',
          'Perfil musical (músicos): foto de perfil y, en cada obra musical, audio y miniatura; se exhiben públicamente en el directorio de músicos.',
        ],
      },
      {
        subtitle: 'Datos de Transacciones',
        bullets: [
          'Historial de compras/ventas: gestión de órdenes y comprobantes.',
          'Datos de pago: los procesa la pasarela (Wompi). La Plataforma NO almacena número de tarjeta ni código de seguridad. Sí guarda la respuesta completa que Wompi envía de cada pago: estado, método, referencia, comprobante y tu correo.',
          'Datos de pago (artistas): el titular, el tipo y número de documento, y la cuenta bancaria (banco, tipo y número) o el celular de Nequi donde recibes lo que te corresponde de tus ventas. Solo se usan para transferirte ese dinero y dejar registro del pago. Los ves y los cambias tú en «Datos de pago»; completos solo los ve el administrador que hace los pagos, y en «Mis pagos» la cuenta se muestra enmascarada (últimos 4 dígitos).',
          'Liquidaciones (artistas): por cada venta pagada se registra lo que te corresponde (valor bruto, comisión de la Plataforma y neto) y, cuando se te paga, la fecha, la referencia de la transferencia y quién la registró.',
        ],
      },
      {
        subtitle: 'Datos de Navegación',
        bullets: [
          'Visualizaciones de obras: se cuenta el total de vistas de cada obra para ordenar el catálogo y mostrar estadísticas al artista. Para no contar dos veces la misma visita, se recuerda durante una hora que ya viste esa obra; no queda guardado en la base de datos.',
          'Dirección IP: en un registro de seguridad se guardan la acción realizada (crear, modificar o eliminar información), la fecha, la dirección IP y, si habías iniciado sesión, tu cuenta. Sirve para detectar accesos o cambios indebidos y para auditoría.',
        ],
      },
    ],
  },
  {
    id: 's5',
    title: 'Tiempo de Conservación',
    blocks: [
      {
        bullets: [
          'Datos de cuenta activa: durante toda la vigencia de la cuenta.',
          'Al eliminar la cuenta se borran tu perfil, tus obras, tus eventos, tus favoritos, tu carrito y los archivos que subiste (lista completa en la sección 10).',
          'Las órdenes de compra, los pagos y la respuesta de Wompi de cada pago (incluido tu correo) se conservan hasta 10 años, como soporte contable y comercial (art. 60 del Código de Comercio y art. 28 de la Ley 962 de 2005) y para atender reclamaciones de consumidores (Ley 1480 de 2011). Pasado ese plazo se eliminan.',
          'Si eres artista y eliminas tu cuenta, tus ventas se conservan en esas órdenes solo con el título de la obra, su precio y tu nombre artístico, sin tu correo, tu teléfono ni otros datos tuyos (ver sección 10).',
          'Tus datos de pago se conservan mientras tengas la cuenta y se borran al eliminarla. Las liquidaciones de tus ventas se conservan hasta 10 años junto con las órdenes, como soporte contable, solo con tu nombre artístico si eliminas tu cuenta.',
          'El registro de seguridad (acción realizada, fecha, IP y, si habías iniciado sesión, tu cuenta) se conserva 1 año; si eliminas tu cuenta, queda sin asociarse a ella.',
          'El registro técnico de envíos de notificaciones se conserva 1 año.',
          'La Plataforma conserva temporalmente el historial del asistente hasta una hora para dar continuidad a las respuestas. Los proveedores externos pueden aplicar sus propios plazos de retención al contenido recibido, según el servicio, el plan y sus condiciones.',
        ],
      },
    ],
  },
  {
    id: 's6',
    title: 'Derechos del Titular',
    blocks: [
      {
        paragraph:
          'Conforme a los artículos 8 y 9 de la Ley 1581 de 2012, tienes los siguientes derechos frente al tratamiento de tus datos:',
        bullets: [
          'Conocer: solicitar qué datos tuyos son tratados y con qué finalidad.',
          'Actualizar: solicitar la corrección de datos desactualizados o incompletos.',
          'Rectificar: solicitar la corrección de errores en tus datos personales.',
          'Suprimir: solicitar la eliminación de tus datos cuando no sean necesarios.',
          'Revocar: retirar el consentimiento otorgado en cualquier momento.',
          'Acceder: obtener copia de los datos que obran en nuestras bases de datos.',
          'Presentar quejas: elevar consultas ante la Superintendencia de Industria y Comercio (SIC).',
        ],
      },
      {
        paragraph:
          'El ejercicio de estos derechos no tiene ningún costo. Plazos de respuesta: 10 días hábiles para consultas y 15 días hábiles para reclamaciones.',
      },
    ],
  },
  {
    id: 's7',
    title: 'Canales para Ejercer tus Derechos',
    blocks: [
      {
        bullets: [
          `Correo electrónico: ${PRIVACY_EMAIL}. Asunto: "Solicitud de derechos ARCO — [Tipo]".`,
          'Eliminar tu cuenta: en la app, Perfil → Configuración → Eliminar cuenta; en la web, Perfil → Zona de peligro.',
        ],
      },
      {
        paragraph:
          'Para tramitar tu solicitud necesitarás: nombre completo, correo electrónico registrado y descripción clara del derecho que deseas ejercer.',
      },
    ],
  },
  {
    id: 's8',
    title: 'Medidas de Seguridad',
    blocks: [
      {
        bullets: [
          'Tu contraseña se guarda protegida de forma irreversible: nadie, ni siquiera el equipo de la Plataforma, puede verla.',
          'La información viaja cifrada entre tu dispositivo y la Plataforma.',
          'Tu sesión vence sola después de un tiempo y hay que volver a iniciarla.',
          'Cada persona solo puede ver y hacer lo que le corresponde a su rol (artista, comprador, gestor cultural o administrador).',
          'Limitamos los intentos de inicio de sesión, de registro y de recuperación de contraseña para impedir que alguien adivine tu contraseña.',
          'Los datos de pago de los artistas solo los ven completos el propio artista y la administración; en los demás lugares aparecen ocultos en parte.',
        ],
      },
    ],
  },
  {
    id: 's9',
    title: 'Transferencia a Terceros',
    blocks: [
      {
        bullets: [
          'Pasarela de pagos (Wompi): para procesar transacciones.',
          'Entidad financiera de la transferencia (banco o Nequi): para pagarte lo que te corresponde de tus ventas, recibe el titular, el documento y la cuenta o el celular de destino.',
          'Proveedor de correo (Resend): envío de verificación, recuperación de contraseña y notificaciones. Recibe tu correo y tu nombre.',
          'Infraestructura en la nube (Railway): alojamiento con garantías de seguridad.',
          'Almacenamiento de archivos (Cloudinary): fotos de perfil, imágenes de obras, afiches de eventos y archivos de músicos (foto, audio y miniaturas). Se borran de allí cuando se borra lo que los contiene.',
          'En la web, los videos de músicos se muestran incrustados desde YouTube, en su modo de privacidad mejorada; al cargarse, Google recibe la IP de tu dispositivo.',
          'Tipografía de la app (Google Fonts): la primera vez que se usa, la app descarga la fuente Inter de los servidores de Google Fonts, que reciben la dirección IP de tu dispositivo. No se les envía tu nombre ni tu correo.',
          'Mapa de eventos en la app (OpenStreetMap): al abrir el mapa de un evento, los mosaicos se piden a los servidores de OpenStreetMap, que reciben la dirección IP de tu dispositivo. No se les envía tu nombre ni tu correo.',
          'Proveedores de IA (Groq y Google Gemini): reciben, según la función, el texto que escribes al asistente y el contexto necesario para responder, los datos de la obra (título, técnica, materiales, dimensiones y descripción) al pedir una mejora, la búsqueda de músicos y el texto o la imagen de un afiche de evento. La Plataforma no adjunta deliberadamente tu nombre, correo ni teléfono como campos de identificación para estas solicitudes; si los escribes en el texto o aparecen en un archivo enviado, también podrían transmitirse.',
          'El contenido enviado se procesa bajo las condiciones del proveedor de IA y del plan configurado. Google informa que el contenido de la capa gratuita de Gemini API puede utilizarse para mejorar sus productos, mientras que en la capa pagada indica que no se utiliza con ese fin. La Plataforma no garantiza qué plan está activo en cada entorno. Evita incluir datos sensibles o información personal de terceros en las consultas y archivos enviados a funciones de IA.',
        ],
      },
      {
        paragraph:
          'La Plataforma NO vende ni alquila datos personales. Cuando solicitas una función de IA, comparte con el proveedor correspondiente solo el contenido necesario para atender esa solicitud, conforme a lo descrito en esta sección.',
      },
    ],
  },
  {
    id: 'eliminar-cuenta',
    title: 'Eliminación de la Cuenta',
    blocks: [
      {
        paragraph:
          'Puedes eliminar tu cuenta en cualquier momento, sin costo. Debes escribir tu contraseña para confirmar.',
      },
      {
        subtitle: 'Dónde hacerlo',
        bullets: [
          'App: Perfil → Configuración → Eliminar cuenta.',
          'Web: Perfil → Zona de peligro → Eliminar mi cuenta.',
        ],
      },
      {
        subtitle: 'Qué se borra',
        bullets: [
          'Tu cuenta y tus datos de acceso (verificaciones de correo y recuperaciones de contraseña).',
          'Tu perfil de artista y tu foto; tus obras con todas sus imágenes y las subastas de esas obras con sus pujas.',
          'Tus pujas en subastas de otras personas.',
          'Los eventos que organizaste, con su afiche y las inscripciones de quienes se anotaron, y tus inscripciones a otros eventos.',
          'Tu perfil de músico, con sus obras musicales (audio y miniaturas), seguidores y reseñas; los artistas y músicos que sigues y las reseñas que escribiste.',
          'Tus favoritos, tu carrito y tus notificaciones.',
          'Tus datos de pago (titular, documento y cuenta o celular de Nequi).',
          'Los archivos que subiste (fotos, imágenes de obras, afiches, audio y miniaturas) también se borran del almacenamiento de archivos.',
        ],
      },
      {
        subtitle: 'Qué se conserva y por qué',
        bullets: [
          'Las órdenes de compra, hasta 10 años: son el soporte contable y comercial de los pagos (art. 60 del Código de Comercio y art. 28 de la Ley 962 de 2005) y sirven para atender reclamaciones de consumidores (Ley 1480 de 2011). Conservan tu nombre y correo si eres el comprador.',
          'La respuesta de Wompi de cada pago (incluido tu correo), junto con la orden, hasta 10 años.',
          'Las liquidaciones de tus ventas, hasta 10 años junto con las órdenes, solo con tu nombre artístico y sin tus datos de pago.',
          'El registro de seguridad (acción realizada e IP), sin asociarse a tu cuenta, hasta cumplir 1 año.',
          'El registro técnico de envíos de notificaciones, sin tu correo ni tu nombre, hasta cumplir 1 año. Puede conservar tu nombre público de las pujas y los datos de tus órdenes de compra.',
        ],
      },
      {
        subtitle: 'Cuentas con obras vendidas',
        paragraph:
          'Puedes eliminar tu cuenta aunque tengas obras vendidas. Las órdenes de esas ventas se conservan hasta 10 años, porque son el soporte contable y la prueba de la compra de quien te compró, solo con el título de la obra, su precio y tu nombre artístico. No conservan tu correo, tu teléfono ni otros datos tuyos, y ya no quedan unidas a tu cuenta. Si alguien está pagando ahora una de tus obras, la eliminación se rechaza con un aviso y no se borra nada: inténtalo de nuevo unas horas después, cuando el pago se confirme o venza el plazo para pagar.',
      },
      {
        subtitle: 'Si no puedes entrar a tu cuenta',
        paragraph: `Pide la eliminación por correo a ${PRIVACY_EMAIL}, desde el correo con el que te registraste, con el asunto "Solicitud de eliminación de cuenta". Plazo de respuesta: 15 días hábiles.`,
      },
    ],
  },
  {
    id: 'contacto',
    title: 'Contacto',
    blocks: [
      {
        bullets: [
          `Correo de privacidad: ${PRIVACY_EMAIL}`,
          'Dirección: Calle 11 # 6-08, San Juan de Pasto, Nariño, Colombia',
        ],
      },
    ],
  },
]
