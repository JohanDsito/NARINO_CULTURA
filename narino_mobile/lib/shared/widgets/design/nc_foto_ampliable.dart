import 'package:flutter/material.dart';

import 'nc_visor_foto.dart';

/// Una foto de perfil que se abre en grande al tocarla (V-0034). Sin foto (solo la inicial) no hace nada y se ve igual.
class NcFotoAmpliable extends StatelessWidget {
  const NcFotoAmpliable({super.key, required this.imagen, required this.nombre, required this.child});

  /// La foto completa; `null` si no hay.
  final ImageProvider? imagen;
  final String nombre;

  /// Cómo se ve la foto en su lugar (el círculo con su anillo).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final foto = imagen;
    if (foto == null) return child;
    void abrir() => NcVisorFoto.abrir(context, imagen: foto, nombre: nombre);
    return Semantics(
      button: true,
      label: 'Ver foto de perfil de $nombre',
      onTap: abrir,
      excludeSemantics: true,
      child: GestureDetector(onTap: abrir, child: child),
    );
  }
}
