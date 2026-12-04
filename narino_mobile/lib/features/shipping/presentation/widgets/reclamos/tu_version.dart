import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../core/constants/limites.dart';
import '../../../../../core/providers/leer_bytes_provider.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/reclamo_model.dart';
import '../../providers/shipping_provider.dart';
import 'elegir_fotos.dart';
import 'fotos_del_reclamo.dart';

/// La versión del artista para la administración: texto, hasta 3 fotos o los dos. El comprador no la ve. Cambiarla
/// reemplaza el texto; las fotos anteriores se quedan si no manda nuevas.
class TuVersion extends ConsumerStatefulWidget {
  const TuVersion({super.key, required this.reclamo, required this.onCambio});

  final ReclamoModel reclamo;

  /// Para volver a cargar las ventas.
  final VoidCallback onCambio;

  @override
  ConsumerState<TuVersion> createState() => _TuVersionState();
}

class _TuVersionState extends ConsumerState<TuVersion> {
  static const _maxFotos = 3;

  late final _texto = TextEditingController(text: widget.reclamo.respuestaDelArtista);
  bool _abierta = false;
  List<XFile> _fotos = [];
  String? _error;
  bool _enviando = false;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    // Dos toques antes de que se redibuje el botón no deben llamar dos veces al servidor
    if (_enviando) return;
    final texto = _texto.text.trim();
    if (texto.isEmpty && _fotos.isEmpty) {
      setState(() => _error = 'Escribe tu versión o adjunta una foto.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _error = null;
      _enviando = true;
    });
    try {
      final fotos = <MultipartFile>[for (final f in _fotos) await contenedor.read(archivoParaSubirProvider)(f)];
      await contenedor.read(shippingRepositoryProvider).responderReclamo(widget.reclamo.id, respuesta: texto, fotos: fotos);
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Le pasamos tu versión a la administración.')));
      if (mounted) {
        setState(() {
          _abierta = false;
          _fotos = [];
        });
        widget.onCambio();
      }
    } catch (e) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final r = widget.reclamo;
    final texto = AppTypography.bodySmall(color: nc.textSecondary);
    final yaRespondio = r.respondioEl != null;
    if (!_abierta) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (yaRespondio) ...[
            Text('Tu versión${r.respuestaDelArtista.isEmpty ? '' : ': ${r.respuestaDelArtista}'}', style: texto),
            FotosDelReclamo(fotos: r.fotosDelArtista, nombre: 'Tus fotos'),
          ],
          NcSecondaryButton(
            label: yaRespondio ? 'Cambiar tu versión' : 'Contar tu versión',
            icon: Icons.edit_note_outlined,
            expand: false,
            onPressed: () => setState(() => _abierta = true),
          ),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: nc.border), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _texto,
            maxLength: Limites.descripcionReclamo,
            minLines: 2,
            maxLines: 5,
            enabled: !_enviando,
            decoration: InputDecoration(
              labelText: 'Tu versión',
              helperText: 'Por ejemplo, la guía de entrega o cómo la empacaste. Solo la ve la administración; si ya '
                  'la contaste, la reemplaza.',
              helperMaxLines: 6,
              errorText: _error,
              errorMaxLines: 2,
            ),
          ),
          if (r.fotosDelArtista.isNotEmpty) ...[
            FotosDelReclamo(fotos: r.fotosDelArtista, nombre: 'Tus fotos'),
            Text('Si adjuntas fotos nuevas, reemplazan a estas.', style: texto),
            const SizedBox(height: 8),
          ],
          ElegirFotos(
            maximo: _maxFotos,
            fotos: _fotos,
            habilitado: !_enviando,
            onCambio: (fotos) => setState(() => _fotos = fotos),
          ),
          const SizedBox(height: 8),
          NcPrimaryButton(
            label: 'Enviar a la administración',
            loading: _enviando,
            onPressed: _enviando ? null : _enviar,
          ),
          TextButton(
            onPressed: _enviando ? null : () => setState(() => _abierta = false),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }
}
