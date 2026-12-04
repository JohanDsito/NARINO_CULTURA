import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'edit_profile_section.dart';
import '../../../../../core/constants/limites.dart';
import '../../../../../core/utils/limite_sin_recortar.dart';

/// "Sobre ti": nombre y, para artistas, municipio y biografía; los demás roles, nombre y apellido (#512), y el
/// comprador y el administrador, también su teléfono (#518).
class EditProfileAboutSection extends StatelessWidget {
  const EditProfileAboutSection({
    super.key,
    required this.nombre,
    required this.ciudad,
    required this.bio,
    required this.esArtista,
    required this.onNombreChanged,
    this.apellido,
    this.extra = const [],
  });

  final TextEditingController nombre;

  /// Apellido de la cuenta, para todos los roles (V-0035): el nombre artístico del artista es aparte y no lo reemplaza.
  final TextEditingController? apellido;
  final TextEditingController ciudad;
  final TextEditingController bio;
  final bool esArtista;

  /// Para refrescar la vista previa de la cabecera.
  final VoidCallback onNombreChanged;

  /// Lo que va al final: el teléfono del comprador y del administrador (#518).
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    return EditProfileSection(
      titulo: 'Sobre ti',
      children: [
        TextFormField(
          controller: nombre,
          textCapitalization: TextCapitalization.words,
          maxLength: Limites.nombreArtistico,
          onChanged: (_) => onNombreChanged(),
          decoration: InputDecoration(
            labelText: esArtista ? 'Nombre artístico' : 'Nombre',
            prefixIcon: const Icon(Icons.person_outline_rounded),
            counterText: '',
          ),
          validator: (v) => (v == null || v.trim().isEmpty)
              ? 'Escribe cómo quieres que te vean'
              : null,
        ),
        if (apellido != null) ...[
          const SizedBox(height: 14),
          TextFormField(
            controller: apellido,
            textCapitalization: TextCapitalization.words,
            maxLength: Limites.apellidos,
            decoration: const InputDecoration(
              labelText: 'Apellido',
              prefixIcon: Icon(Icons.badge_outlined),
              counterText: '',
            ),
            // V-0035: el mismo aviso que la web; una cuenta vieja puede no tener apellido
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Escribe tu apellido para guardar los cambios'
                : null,
          ),
        ],
        if (esArtista) ...[
          const SizedBox(height: 14),
          TextFormField(
            controller: ciudad,
            textCapitalization: TextCapitalization.words,
            maxLength: Limites.municipio,
            decoration: const InputDecoration(
              labelText: 'Municipio (opcional)',
              hintText: 'Ej.: Pasto, Ipiales, Tumaco',
              prefixIcon: Icon(Icons.place_outlined),
              counterText: '',
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: bio,
            minLines: 3,
            maxLines: 6,
            maxLength: Limites.biografia,
            // TextField sin límite en el backend: un texto anterior más largo no se recorta
            maxLengthEnforcement: MaxLengthEnforcement.none,
            inputFormatters: const [LimiteSinRecortar(Limites.biografia)],
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Biografía (opcional)',
              hintText: 'Tu historia, tu técnica, lo que te inspira…',
              alignLabelWithHint: true,
            ),
          ),
        ],
        ...extra,
      ],
    );
  }
}
