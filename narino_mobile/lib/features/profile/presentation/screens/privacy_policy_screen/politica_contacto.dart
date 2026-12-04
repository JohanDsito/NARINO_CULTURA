import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/utils/storage_utils.dart';

/// Correo para ejercer los derechos sobre los datos personales (el mismo de la web, `PRIVACY_EMAIL`).
const kCorreoPrivacidad = 'narinocultura@gmail.com';

/// Abre un correo a [kCorreoPrivacidad] con la plantilla ARCO.
///
/// canLaunchUrl('mailto:') da false en Android 11+ sin <queries>: se intenta
/// abrir directo y, si no hay app de correo, se copia la dirección.
Future<void> escribirAPrivacidad(BuildContext context) async {
  final uri = Uri(
    scheme: 'mailto',
    path: kCorreoPrivacidad,
    queryParameters: {
      'subject': 'Solicitud de derechos ARCO — [Tipo de solicitud]',
      'body': 'Nombre completo: \nCorreo registrado: \nTipo de solicitud: \n'
          'Descripción: ',
    },
  );
  var abierto = false;
  try {
    abierto = await launchUrl(uri);
  } catch (_) {}
  if (abierto || !context.mounted) return;
  await Clipboard.setData(const ClipboardData(text: kCorreoPrivacidad));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('No encontramos una app de correo. Copiamos la '
          'dirección para que la pegues.')));
}

/// Lleva a eliminar la cuenta. La política se lee sin sesión, pero la pantalla
/// de eliminación exige una: sin sesión se avisa y se lleva al inicio de sesión.
Future<void> irAEliminarCuenta(BuildContext context) async {
  final conSesion = await StorageUtils.hasToken();
  if (!context.mounted) return;
  if (conSesion) {
    context.push('/profile/delete-account');
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Inicia sesión para eliminar tu cuenta desde la app. Si '
          'no puedes entrar, escríbenos al correo de privacidad.')));
  context.push('/login');
}
