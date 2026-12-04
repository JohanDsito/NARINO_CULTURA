import 'package:flutter/widgets.dart';

import '../../../domain/colaborador_taller.dart';

/// Un colaborador del taller mientras se edita: un campo por dato.
class ColaboradorEditable {
  ColaboradorEditable({String nombre = '', String oficio = '', String enlace = ''})
      : nombre = TextEditingController(text: nombre),
        oficio = TextEditingController(text: oficio),
        enlace = TextEditingController(text: enlace);

  factory ColaboradorEditable.desde(ColaboradorTaller c) =>
      ColaboradorEditable(nombre: c.nombre, oficio: c.oficio, enlace: c.artistaSlug ?? '');

  final TextEditingController nombre;
  final TextEditingController oficio;
  final TextEditingController enlace;

  /// Nombre y oficio son obligatorios; el enlace, no.
  bool get completo => nombre.text.trim().isNotEmpty && oficio.text.trim().isNotEmpty;

  ColaboradorTaller aColaborador() {
    final slug = slugDeEnlace(enlace.text);
    return ColaboradorTaller(
      nombre: nombre.text.trim(),
      oficio: oficio.text.trim(),
      artistaSlug: slug.isEmpty ? null : slug,
    );
  }

  void dispose() {
    nombre.dispose();
    oficio.dispose();
    enlace.dispose();
  }
}
