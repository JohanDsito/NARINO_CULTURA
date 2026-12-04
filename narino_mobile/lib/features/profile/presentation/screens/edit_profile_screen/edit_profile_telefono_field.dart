import 'package:flutter/material.dart';

import '../../../../../core/constants/limites.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../core/utils/telefono.dart';

/// El teléfono opcional de la cuenta: en «Contacto y redes» para el gestor y el artista, y en «Sobre ti» para el
/// comprador y el administrador, que no publican su contacto (#518).
class EditProfileTelefonoField extends StatelessWidget {
  const EditProfileTelefonoField({super.key, required this.controller, required this.guardado});

  final TextEditingController controller;

  /// El teléfono que ya tenía: si no lo cambia no se valida (una cuenta vieja fuera de la regla puede guardar el resto).
  final String guardado;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.phone,
      maxLength: Limites.telefono,
      decoration: const InputDecoration(
        labelText: TextosPerfil.telefonoOpcional,
        prefixIcon: Icon(Icons.phone_outlined),
        counterText: '',
      ),
      validator: (v) => v?.trim() == guardado ? null : validarTelefono(v),
    );
  }
}
