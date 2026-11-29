/** Texto de la política de privacidad (v1.2). Debe coincidir con el de la app móvil. */
export const PRIVACY_VERSION = '1.2'
export const PRIVACY_DATE = '28 de noviembre de 2026'
// TODO(usuaria): correo real de privacidad pendiente (este es provisional, igual al de la app)
export const PRIVACY_EMAIL = 'privacidad@nariniocultura.edu.co'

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
  'La Plataforma NO vende, alquila ni comparte datos personales con fines comerciales.',
  'Los pagos los procesa Wompi. La Plataforma NO almacena datos de tarjetas.',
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
          'El consentimiento expreso se recoge mediante un checkbox obligatorio en el formulario de registro. El usuario no puede crear una cuenta sin haber aceptado expresamente esta política.',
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
          'Contraseña (hash cifrado): autenticación segura.',
          'Teléfono (opcional): contacto en transacciones.',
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
          'Las órdenes de compra NO se borran: se conservan con tu nombre y correo como soporte contable y tributario de los pagos, para atender reclamaciones de consumidores (Ley 1480 de 2011) y como historial de ventas de los artistas. No fijamos un plazo propio: se conservan mientras esas obligaciones lo exijan.',
          'Una cuenta con obras vendidas no se puede eliminar: escríbenos y la desactivaremos (ver sección 10).',
          'El registro de seguridad (acción realizada e IP) se conserva sin asociarse a tu cuenta.',
          'La conversación con el asistente se recuerda hasta una hora para dar continuidad a las respuestas.',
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
          'Autenticación con tokens JWT firmados (HS256): el acceso dura 30 minutos y la sesión se renueva hasta por 7 días.',
          'Contraseñas almacenadas con Argon2 (nunca en texto plano).',
          'Comunicaciones cifradas mediante HTTPS/TLS.',
          'Control de acceso por roles (artista, comprador, gestor, administrador).',
          'Protección contra inyección SQL mediante ORM de Django.',
          'Límite de 5 intentos por minuto para iniciar sesión o registrarse, y de 3 solicitudes por hora para recuperar la contraseña.',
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
          'Proveedor de correo (Resend, con respaldo por SMTP): envío de verificación, recuperación de contraseña y notificaciones. Recibe tu correo y tu nombre.',
          'Infraestructura cloud (Railway): alojamiento con garantías de seguridad.',
          'Almacenamiento de archivos (Cloudinary): fotos de perfil, imágenes de obras, afiches de eventos y archivos de músicos (foto, audio y miniaturas). Se borran de allí cuando se borra lo que los contiene.',
          'En la web, los videos de músicos se muestran incrustados desde YouTube (youtube-nocookie.com); al cargarse, Google recibe la IP de tu dispositivo.',
          'Tipografía de la app (Google Fonts): la primera vez que se usa, la app descarga la fuente Inter de los servidores de Google Fonts, que reciben la dirección IP de tu dispositivo. No se les envía tu nombre ni tu correo.',
          'Mapa de eventos en la app (OpenStreetMap): al abrir el mapa de un evento, los mosaicos se piden a los servidores de OpenStreetMap, que reciben la dirección IP de tu dispositivo. No se les envía tu nombre ni tu correo.',
          'Proveedores de IA (Groq y Google Gemini; por defecto se consulta primero Groq y, si no responde, Gemini): el texto que escribes al asistente, los datos de la obra (título, técnica, materiales, dimensiones y descripción) cuando pides una descripción con IA, el texto de tus búsquedas de músicos y, al analizar el afiche de un evento, su texto y su imagen (la imagen solo a Gemini). No se envían tu nombre, correo ni teléfono.',
        ],
      },
      {
        paragraph:
          'La Plataforma NO vende, alquila ni comparte datos personales con fines comerciales.',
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
          'Los archivos que subiste (fotos, imágenes de obras, afiches, audio y miniaturas) también se borran del almacenamiento de archivos.',
        ],
      },
      {
        subtitle: 'Qué se conserva y por qué',
        bullets: [
          'Las órdenes de compra, con tu nombre y correo: son el soporte contable y tributario de los pagos, sirven para atender reclamaciones de consumidores (Ley 1480 de 2011) y son el historial de ventas de los artistas.',
          'La respuesta de Wompi de cada pago (incluido tu correo), junto con la orden.',
          'El registro de seguridad (acción realizada e IP), sin asociarse a tu cuenta.',
          'El registro técnico de envíos de notificaciones, sin tu correo ni tu nombre. Puede conservar tu nombre público de las pujas y los datos de tus órdenes de compra.',
        ],
      },
      {
        subtitle: 'Cuentas con obras vendidas',
        paragraph:
          'Si tienes obras vendidas la cuenta no se puede eliminar desde la app ni la web, porque el historial de ventas debe conservarse. Escríbenos y la desactivaremos.',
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
