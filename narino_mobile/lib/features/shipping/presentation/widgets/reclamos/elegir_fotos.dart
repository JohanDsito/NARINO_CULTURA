import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../core/archivos/regla_de_archivo.dart';
import '../../../../../core/providers/leer_bytes_provider.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/dialogs/elegir_origen_foto.dart';

/// Hasta [maximo] fotos para un reclamo: cada una se revisa (formato y peso) al elegirla, se ve en miniatura y se puede
/// quitar. La lista la guarda quien la usa, que decide si la manda; las fotos que recibe son las que se eligieron aquí.
class ElegirFotos extends ConsumerStatefulWidget {
  const ElegirFotos({
    super.key,
    required this.maximo,
    required this.fotos,
    required this.onCambio,
    this.habilitado = true,
  });

  final int maximo;
  final List<XFile> fotos;
  final ValueChanged<List<XFile>> onCambio;

  /// Mientras se envía no se agregan ni se quitan.
  final bool habilitado;

  @override
  ConsumerState<ElegirFotos> createState() => _ElegirFotosState();
}

class _ElegirFotosState extends ConsumerState<ElegirFotos> {
  final _picker = ImagePicker();
  String? _error;

  /// Los bytes que se leyeron para revisar cada foto: con ellos se dibuja su miniatura.
  final _bytes = <XFile, Uint8List>{};

  Future<void> _agregar() async {
    final origen = await elegirOrigenFoto(context);
    if (origen == null) return;
    final foto = await _picker.pickImage(source: origen, maxWidth: 2400, imageQuality: 85);
    if (foto == null || !mounted) return;
    final bytes = await ref.read(leerBytesProvider)(foto);
    if (!mounted) return;
    final error = ReglaDeArchivo.errorDe(bytes, const [ReglaDeArchivo.imagen]);
    setState(() => _error = error);
    if (error != null) return;
    _bytes[foto] = bytes;
    widget.onCambio([...widget.fotos, foto]);
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final texto = AppTypography.bodySmall(color: nc.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Fotos (opcional, hasta ${widget.maximo})', style: texto),
        for (final (i, foto) in widget.fotos.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Semantics(
                  label: 'Foto ${i + 1}',
                  image: true,
                  excludeSemantics: true,
                  child: Container(
                    width: 64,
                    height: 64,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      border: Border.all(color: nc.border),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Image.memory(
                      _bytes[foto]!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Center(child: Icon(Icons.image_outlined, color: nc.textSecondary)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: widget.habilitado
                      ? () {
                          _bytes.remove(foto);
                          widget.onCambio([...widget.fotos]..removeAt(i));
                        }
                      : null,
                  child: const Text('Quitar'),
                ),
              ],
            ),
          ),
        if (widget.fotos.length < widget.maximo)
          TextButton.icon(
            onPressed: widget.habilitado ? _agregar : null,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Agregar foto'),
          ),
        if (_error != null) Text(_error!, style: AppTypography.bodySmall(color: nc.error)),
      ],
    );
  }
}
