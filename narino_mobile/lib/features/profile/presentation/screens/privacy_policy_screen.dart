import 'package:flutter/material.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import 'privacy_policy_screen/policy_bullet.dart';
import 'privacy_policy_screen/policy_channels_section.dart';
import 'privacy_policy_screen/policy_delete_account_section.dart';
import 'privacy_policy_screen/policy_intro.dart';
import 'privacy_policy_screen/policy_rights_section.dart';
import 'privacy_policy_screen/politica_contacto.dart';
import 'privacy_policy_screen/policy_info_row.dart';
import 'privacy_policy_screen/policy_paragraph.dart';
import 'privacy_policy_screen/policy_section.dart';
import 'privacy_policy_screen/policy_subtitle.dart';

/// Política de privacidad. El texto legal se conserva tal cual; aquí solo
/// cambia la presentación (secciones plegables, derechos y canales a la vista).
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacidad')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const PolicyIntro(),
          const PolicySection(
            numero: 1,
            titulo: 'Responsable del Tratamiento',
            children: [
              PolicyParagraph(
                  'El responsable del tratamiento es el equipo de desarrollo del proyecto '
                  'Nariño Cultura, conformado por estudiantes del programa de Ingeniería '
                  'de Software de la Universidad Cooperativa de Colombia, sede San Juan de '
                  'Pasto, Nariño.'),
              SizedBox(height: 10),
              PolicyInfoRow('Proyecto', 'Nariño Cultura'),
              PolicyInfoRow('Institución',
                  'Universidad Cooperativa de Colombia — Sede Pasto'),
              PolicyInfoRow('Correo de contacto', kCorreoPrivacidad),
              PolicyInfoRow('Dirección',
                  'Calle 11 # 6-08, San Juan de Pasto, Nariño, Colombia'),
            ],
          ),
          const PolicySection(
            numero: 2,
            titulo: 'Marco Legal Aplicable',
            children: [
              PolicyBullet(
                  'Ley 1581 de 2012 — Ley Estatutaria de Protección de Datos Personales.'),
              PolicyBullet(
                  'Decreto 1377 de 2013 — Reglamenta parcialmente la Ley 1581 de 2012 (hoy compilado en el Decreto 1074 de 2015, Decreto Único Reglamentario del Sector Comercio).'),
              PolicyBullet(
                  'Ley 1266 de 2008 — Disposiciones generales sobre Hábeas Data.'),
              PolicyBullet(
                  'Ley 1480 de 2011 — Estatuto del Consumidor (conservación de los soportes de compra).'),
              PolicyBullet(
                  'Circular Única de la SIC — Instrucciones sobre tratamiento de información personal.'),
            ],
          ),
          const PolicySection(
            numero: 3,
            titulo: 'Autorización para el Tratamiento',
            children: [
              PolicyParagraph(
                  'El consentimiento expreso se recoge mediante una casilla obligatoria en el formulario de registro, aparte de la de los Términos y condiciones, y el servidor no crea la cuenta si no recibe esa aceptación. Se guardan la versión de cada documento que aceptaste y la fecha y hora de la aceptación, mientras tu cuenta exista. Al pagar, la orden guarda la versión de los Términos que aceptaste.'),
              SizedBox(height: 10),
              PolicyParagraph(
                  'Si publicamos una versión nueva, al entrar te pedimos aceptarla, con los dos documentos y las dos casillas. Puedes seguir navegando sin aceptarla, pero no comprar, pujar, publicar obras ni entregar tus ventas hasta hacerlo.'),
            ],
          ),
          const PolicySection(
            numero: 4,
            titulo: 'Datos Recolectados y Finalidades',
            children: [
              PolicySubtitle('Datos de Identificación (todos los usuarios)'),
              PolicyBullet(
                  'Nombre completo y nombre artístico: identificación dentro de la Plataforma.'),
              PolicyBullet(
                  'Correo electrónico: gestión de cuenta y notificaciones.'),
              PolicyBullet(
                  'Contraseña: para que solo tú entres a tu cuenta. Se guarda protegida y nadie puede verla.'),
              PolicyBullet(
                  'Teléfono (opcional): contacto en transacciones. Si eres gestor cultural o artista, solo se muestra en público si enciendes «Mostrar mi contacto y mis enlaces en público»; si eres comprador o administrador, no se muestra en público.'),
              PolicyBullet(
                  'Contacto y redes (opcional): sitio web, Instagram, Facebook, TikTok y YouTube. Solo los agregan el gestor cultural y el artista, que son quienes los publican: se guardan en tu cuenta y solo se muestran en público si enciendes «Mostrar mi contacto y mis enlaces en público», que está apagado por defecto, junto a los eventos que organizas y con tu teléfono si lo diste. El comprador y el administrador no los agregan, y si tu cuenta pasa a uno de esos roles, se borran. Los artistas y músicos muestran además los enlaces y el contacto de su perfil artístico o musical, que ya son públicos.'),
              PolicySubtitle('Datos del Perfil Artístico (artistas)'),
              PolicyBullet(
                  'Fotografía de perfil y obras: exhibición pública en catálogo.'),
              PolicyBullet('Biografía y trayectoria: presentación al público.'),
              PolicyBullet(
                  'Disciplina y técnicas: categorización en el catálogo.'),
              PolicyBullet(
                  'Perfil musical (músicos): foto de perfil y, en cada obra musical, audio y miniatura; se exhiben públicamente en el directorio de músicos.'),
              PolicySubtitle('Datos de Transacciones'),
              PolicyBullet(
                  'Historial de compras/ventas: gestión de órdenes y comprobantes.'),
              PolicyBullet(
                  'Datos de pago: los procesa la pasarela (Wompi). La Plataforma NO almacena número de tarjeta ni código de seguridad. Sí guarda la respuesta completa que Wompi envía de cada pago: estado, método, referencia, comprobante y tu correo.'),
              PolicyBullet(
                  'Datos de pago (artistas): el titular, el tipo y número de documento, y la cuenta bancaria (banco, tipo y número) o el celular de Nequi donde recibes lo que te corresponde de tus ventas. Solo se usan para transferirte ese dinero y dejar registro del pago. Los ves y los cambias tú en «Datos de pago»; completos solo los ve el administrador que hace los pagos, y en «Mis pagos» la cuenta se muestra enmascarada (últimos 4 dígitos).'),
              PolicyBullet(
                  'Liquidaciones (artistas): por cada venta pagada se registra lo que te corresponde (valor bruto, comisión de la Plataforma y neto) y, cuando se te paga, la fecha, la referencia de la transferencia y quién la registró.'),
              PolicySubtitle('Datos de Entrega'),
              PolicyBullet(
                  'Compradores: «Mis direcciones» guarda, para cada dirección, el nombre de quien recibe, el teléfono, el departamento y el municipio, la dirección, el barrio y las indicaciones. Al pagar, la orden guarda una copia de la dirección elegida.'),
              PolicyBullet(
                  'Artistas: «Envíos» guarda el municipio desde donde despachas, el punto donde se recoge y su horario, y tus tarifas. El punto de entrega lo ve solo quien ya pagó una obra tuya para recogerla.'),
              PolicyBullet(
                  'Envío de una orden: se guardan la transportadora, la guía, el enlace de seguimiento, la foto de la guía (si la subes) y las fechas de cada paso.'),
              PolicyBullet(
                  'Quién ve tu dirección de entrega: tú; el artista de esa venta, solo mientras prepara y entrega tu pedido (después ve únicamente el nombre de quien recibe y el municipio); la administración, para soporte y reclamos; y la transportadora que el artista elija, que la recibe del artista para llevar la obra.'),
              PolicyBullet(
                  'Reclamos: si usas «Tengo un problema», se guardan el motivo, lo que cuentas y las fotos que adjuntas. Los ven tú, el artista de esa venta y la administración, y se conservan con la orden.'),
              PolicyBullet(
                  'Devoluciones: en un retracto, el comprador recibe la dirección que el artista indique para devolver la obra.'),
              PolicySubtitle('Datos de Navegación'),
              PolicyBullet(
                  'Visualizaciones de obras: se cuenta el total de vistas de cada obra para ordenar el catálogo y mostrar estadísticas al artista. Para no contar dos veces la misma visita, se recuerda durante una hora que ya viste esa obra; no queda guardado en la base de datos.'),
              PolicyBullet(
                  'Dirección IP: en un registro de seguridad se guardan la acción realizada (crear, modificar o eliminar información), la fecha, la dirección IP y, si habías iniciado sesión, tu cuenta. Sirve para detectar accesos o cambios indebidos y para auditoría.'),
            ],
          ),
          const PolicySection(
            numero: 5,
            titulo: 'Tiempo de Conservación',
            children: [
              PolicyBullet(
                  'Datos de cuenta activa: durante toda la vigencia de la cuenta.'),
              PolicyBullet(
                  'Al eliminar la cuenta se borran tu perfil, tus obras, tus eventos, tus favoritos, tu carrito y los archivos que subiste (lista completa en la sección 10).'),
              PolicyBullet(
                  'Las órdenes de compra, los pagos y la respuesta de Wompi de cada pago (incluido tu correo) se conservan hasta 10 años, como soporte contable y comercial (art. 60 del Código de Comercio y art. 28 de la Ley 962 de 2005) y para atender reclamaciones de consumidores (Ley 1480 de 2011). Pasado ese plazo se eliminan.'),
              PolicyBullet(
                  'Si eres artista y eliminas tu cuenta, tus ventas se conservan en esas órdenes solo con el título de la obra, su precio y tu nombre artístico, sin tu correo, tu teléfono ni otros datos tuyos (ver sección 10).'),
              PolicyBullet(
                  'Tus datos de pago se conservan mientras tengas la cuenta y se borran al eliminarla. Las liquidaciones de tus ventas se conservan hasta 10 años junto con las órdenes, como soporte contable, solo con tu nombre artístico si eliminas tu cuenta.'),
              PolicyBullet(
                  'El registro de seguridad (acción realizada, fecha, IP y, si habías iniciado sesión, tu cuenta) se conserva 1 año; si eliminas tu cuenta, queda sin asociarse a ella.'),
              PolicyBullet(
                  'El registro técnico de envíos de notificaciones se conserva 1 año.'),
              PolicyBullet(
                  'La copia de la dirección, el envío y los reclamos se conservan con la orden, hasta 10 años, como soporte de la venta.'),
              PolicyBullet(
                  '«Mis direcciones» y tus «Envíos» se borran al eliminar tu cuenta.'),
              PolicyBullet(
                  'La Plataforma conserva temporalmente el historial del asistente hasta una hora para dar continuidad a las respuestas. Los proveedores externos pueden aplicar sus propios plazos de retención al contenido recibido, según el servicio, el plan y sus condiciones.'),
            ],
          ),
          const PolicyRightsSection(),
          const PolicyChannelsSection(),
          const PolicySection(
            numero: 8,
            titulo: 'Medidas de Seguridad',
            children: [
              PolicyBullet(
                  'Tu contraseña se guarda protegida de forma irreversible: nadie, ni siquiera el equipo de la Plataforma, puede verla.'),
              PolicyBullet(
                  'La información viaja cifrada entre tu dispositivo y la Plataforma.'),
              PolicyBullet('Tu sesión vence sola después de un tiempo y hay que volver a iniciarla.'),
              PolicyBullet(
                  'Cada persona solo puede ver y hacer lo que le corresponde a su rol (artista, comprador, gestor cultural o administrador).'),
              PolicyBullet(
                  'Limitamos los intentos de inicio de sesión, de registro y de recuperación de contraseña para impedir que alguien adivine tu contraseña.'),
              PolicyBullet(
                  'Los datos de pago de los artistas solo los ven completos el propio artista y la administración; en los demás lugares aparecen ocultos en parte.'),
            ],
          ),
          const PolicySection(
            numero: 9,
            titulo: 'Transferencia a Terceros',
            children: [
              PolicyBullet(
                  'Pasarela de pagos (Wompi): para procesar transacciones.'),
              PolicyBullet(
                  'Entidad financiera de la transferencia (banco o Nequi): para pagarte lo que te corresponde de tus ventas, recibe el titular, el documento y la cuenta o el celular de destino.'),
              PolicyBullet(
                  'Transportadoras (Servientrega, Interrapidísimo, Coordinadora, Envía, 4-72 u otra): el artista les da el nombre, el teléfono y la dirección de quien recibe para llevar la obra. La Plataforma no se los envía directamente.'),
              PolicyBullet(
                  'Comprador que presenta una queja: si la necesita para reclamar por una compra (art. 53 de la Ley 1480 de 2011), recibe del artista de esa venta solo la identificación que exige la ley para esa queja: el nombre o la razón social, el documento y un dato de contacto. Nunca su dirección de despacho ni sus otras ventas.'),
              PolicyBullet(
                  'Proveedor de correo (Resend): envío de verificación, recuperación de contraseña y notificaciones. Recibe tu correo y tu nombre.'),
              PolicyBullet(
                  'Infraestructura en la nube (Railway): alojamiento con garantías de seguridad.'),
              PolicyBullet(
                  'Almacenamiento de archivos (Cloudinary): fotos de perfil, imágenes de obras, afiches de eventos y archivos de músicos (foto, audio y miniaturas). Se borran de allí cuando se borra lo que los contiene.'),
              PolicyBullet(
                  'En la web, los videos de músicos se muestran incrustados desde YouTube, en su modo de privacidad mejorada; al cargarse, Google recibe la IP de tu dispositivo.'),
              PolicyBullet(
                  'Tipografía de la app (Google Fonts): la primera vez que se usa, la app descarga la fuente Inter de los servidores de Google Fonts, que reciben la dirección IP de tu dispositivo. No se les envía tu nombre ni tu correo.'),
              PolicyBullet(
                  'Mapa de eventos en la app (OpenStreetMap): al abrir el mapa de un evento, los mosaicos se piden a los servidores de OpenStreetMap, que reciben la dirección IP de tu dispositivo. No se les envía tu nombre ni tu correo.'),
              PolicyBullet(
                  'Proveedores de IA (Groq y Google Gemini): reciben, según la función, el texto que escribes al asistente y el contexto necesario para responder, los datos de la obra (título, técnica, materiales, dimensiones y descripción) al pedir una mejora, la búsqueda de músicos y el texto o la imagen de un afiche de evento. La Plataforma no adjunta deliberadamente tu nombre, correo ni teléfono como campos de identificación para estas solicitudes; si los escribes en el texto o aparecen en un archivo enviado, también podrían transmitirse.'),
              PolicyBullet(
                  'El contenido enviado se procesa bajo las condiciones del proveedor de IA y del plan configurado. Google informa que el contenido de la capa gratuita de Gemini API puede utilizarse para mejorar sus productos, mientras que en la capa pagada indica que no se utiliza con ese fin. La Plataforma no garantiza qué plan está activo en cada entorno. Evita incluir datos sensibles o información personal de terceros en las consultas y archivos enviados a funciones de IA.'),
              SizedBox(height: 8),
              PolicyParagraph(
                  'La Plataforma NO vende ni alquila datos personales. Cuando solicitas una función de IA, comparte con el proveedor correspondiente solo el contenido necesario para atender esa solicitud, conforme a lo descrito en esta sección.'),
            ],
          ),
          const PolicyDeleteAccountSection(),
          const PolicySection(
            numero: 11,
            titulo: 'Contacto',
            children: [
              PolicyInfoRow('Correo de privacidad', kCorreoPrivacidad),
              PolicyInfoRow('Dirección',
                  'Calle 11 # 6-08, San Juan de Pasto, Nariño, Colombia'),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Nariño Cultura · Versión 1.7 · San Juan de Pasto, Nariño, 4 de diciembre de 2026\n'
            'Universidad Cooperativa de Colombia · Ingeniería de Software',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall(color: nc.textMuted),
          ),
        ],
      ),
    );
  }
}
