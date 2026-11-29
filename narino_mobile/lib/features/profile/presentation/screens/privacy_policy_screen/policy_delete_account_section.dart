import 'package:flutter/material.dart';

import 'policy_bullet.dart';
import 'policy_paragraph.dart';
import 'policy_section.dart';
import 'policy_subtitle.dart';
import 'politica_contacto.dart';

/// Sección 10: cómo eliminar la cuenta y qué se borra o se conserva.
class PolicyDeleteAccountSection extends StatelessWidget {
  const PolicyDeleteAccountSection({super.key});

  @override
  Widget build(BuildContext context) {
    return const PolicySection(
      numero: 10,
      titulo: 'Eliminación de la Cuenta',
      children: [
        PolicyParagraph(
            'Puedes eliminar tu cuenta en cualquier momento, sin costo. Debes '
            'escribir tu contraseña para confirmar.'),
        PolicySubtitle('Dónde hacerlo'),
        PolicyBullet('App: Perfil → Configuración → Eliminar cuenta.'),
        PolicyBullet('Web: Perfil → Zona de peligro → Eliminar mi cuenta.'),
        PolicySubtitle('Qué se borra'),
        PolicyBullet('Tu cuenta y tus datos de acceso (verificaciones de '
            'correo y recuperaciones de contraseña).'),
        PolicyBullet('Tu perfil de artista y tu foto; tus obras con todas sus '
            'imágenes y las subastas de esas obras con sus pujas.'),
        PolicyBullet('Tus pujas en subastas de otras personas.'),
        PolicyBullet('Los eventos que organizaste, con su afiche y las '
            'inscripciones de quienes se anotaron, y tus inscripciones a otros eventos.'),
        PolicyBullet('Tu perfil de músico, con sus obras musicales (audio y '
            'miniaturas), seguidores y reseñas; los artistas y músicos que '
            'sigues y las reseñas que escribiste.'),
        PolicyBullet('Tus favoritos, tu carrito y tus notificaciones.'),
        PolicyBullet(
            'Los archivos que subiste (fotos, imágenes de obras, afiches, '
            'audio y miniaturas) también se borran del almacenamiento de '
            'archivos.'),
        PolicySubtitle('Qué se conserva y por qué'),
        PolicyBullet(
            'Las órdenes de compra, con tu nombre y correo: son el soporte '
            'contable y tributario de los pagos, sirven para atender '
            'reclamaciones de consumidores (Ley 1480 de 2011) y son el '
            'historial de ventas de los artistas.'),
        PolicyBullet(
            'La respuesta de Wompi de cada pago (incluido tu correo), junto '
            'con la orden.'),
        PolicyBullet(
            'El registro de seguridad (acción realizada e IP), sin asociarse a '
            'tu cuenta.'),
        PolicyBullet(
            'El registro técnico de envíos de notificaciones, sin tu correo '
            'ni tu nombre. Puede conservar tu nombre público de las pujas y '
            'los datos de tus órdenes de compra.'),
        PolicySubtitle('Cuentas con obras vendidas'),
        PolicyParagraph(
            'Si tienes obras vendidas la cuenta no se puede eliminar desde la '
            'app ni la web, porque el historial de ventas debe conservarse. '
            'Escríbenos y la desactivaremos.'),
        PolicySubtitle('Si no puedes entrar a tu cuenta'),
        PolicyParagraph(
            'Pide la eliminación por correo a $kCorreoPrivacidad, desde el '
            'correo con el que te registraste, con el asunto "Solicitud de '
            'eliminación de cuenta". Plazo de respuesta: 15 días hábiles.'),
      ],
    );
  }
}
