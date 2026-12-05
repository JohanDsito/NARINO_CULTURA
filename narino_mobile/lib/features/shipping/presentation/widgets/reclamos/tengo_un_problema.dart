import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../core/constants/limites.dart';
import '../../../../../core/providers/leer_bytes_provider.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/envio_model.dart';
import '../../providers/shipping_provider.dart';
import 'elegir_fotos.dart';

/// «Tengo un problema» (V-0037, F, RF46): el motivo (los que aplican hoy al pedido), qué pasó y hasta 5 fotos. Los
/// mensajes son los del backend y la web. Se monta solo cuando el pedido trae motivos.
class TengoUnProblema extends ConsumerStatefulWidget {
  const TengoUnProblema({super.key, required this.envio, required this.onCambio});

  final EnvioModel envio;

  /// Para volver a cargar el pedido.
  final VoidCallback onCambio;

  @override
  ConsumerState<TengoUnProblema> createState() => _TengoUnProblemaState();
}

class _TengoUnProblemaState extends ConsumerState<TengoUnProblema> {
  static const _maxFotos = 5;

  // El retracto es «sin dar razones» y cancelar no necesita explicación; los demás cuentan qué pasó
  static const _sinExplicacion = {'RETRACTO', 'CANCELAR'};
  static const _ayuda = {
    'CANCELAR': 'Le pedimos al artista que acepte. Si ya pasó su plazo de despacho, se cancela de una vez.',
    'RETRACTO': 'Tienes derecho a devolverla sin dar razones hasta 5 días hábiles después de recibirla. El envío de la '
        'devolución lo pagas tú.',
  };

  final _que = TextEditingController();
  bool _abierto = false;
  late String? _motivo = widget.envio.motivos.length == 1 ? widget.envio.motivos.single.codigo : null;
  List<XFile> _fotos = [];
  String? _errorMotivo;
  String? _errorQue;
  bool _enviando = false;

  @override
  void dispose() {
    _que.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    // Dos toques antes de que se redibuje el botón no deben llamar dos veces al servidor
    if (_enviando) return;
    final motivo = _motivo;
    // Con «Cancelar» no se muestran qué pasó ni las fotos: tampoco se validan ni se mandan, aunque se hayan elegido
    final cancelar = motivo == 'CANCELAR';
    setState(() {
      _errorMotivo = motivo == null ? 'Elige qué pasó.' : null;
      _errorQue = motivo != null && !_sinExplicacion.contains(motivo) && _que.text.trim().isEmpty
          ? 'Cuéntanos qué pasó.'
          : null;
    });
    if (motivo == null || _errorQue != null) return;
    final messenger = ScaffoldMessenger.of(context);
    // Se toma antes de esperar: si la persona sale mientras se envía, `ref` ya no sirve
    final contenedor = ProviderScope.containerOf(context, listen: false);
    setState(() => _enviando = true);
    try {
      final fotos = <MultipartFile>[
        if (!cancelar)
          for (final f in _fotos) await contenedor.read(archivoParaSubirProvider)(f),
      ];
      await contenedor.read(shippingRepositoryProvider).abrirReclamo(
            widget.envio.id,
            motivo: motivo,
            descripcion: cancelar ? '' : _que.text.trim(),
            fotos: fotos,
          );
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
            content: Text(cancelar ? 'Enviamos tu solicitud de cancelación.' : 'Recibimos tu reporte.')));
      if (mounted) {
        setState(() => _abierto = false);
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
    final motivos = widget.envio.motivos;
    if (!_abierto) {
      return Align(
        alignment: Alignment.centerRight,
        child: NcSecondaryButton(
          label: TextosReclamo.tengoUnProblema,
          icon: Icons.report_problem_outlined,
          expand: false,
          onPressed: () => setState(() => _abierto = true),
        ),
      );
    }
    final nc = context.nc;
    final motivo = _motivo;
    final cancelar = motivo == 'CANCELAR';
    final opcional = motivo != null && _sinExplicacion.contains(motivo);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: nc.border), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('¿Qué pasó?', style: AppTypography.labelSemiBold(color: nc.textPrimary)),
          // Las opciones pintan su toque en un Material propio: el fondo de la tarjeta lo taparía
          Material(
            type: MaterialType.transparency,
            child: RadioGroup<String>(
              groupValue: motivo,
              onChanged: (v) => setState(() => _motivo = v),
              child: Column(
                children: [
                  for (final m in motivos)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: m.codigo,
                      enabled: !_enviando,
                      title: Text(m.etiqueta),
                    ),
                ],
              ),
            ),
          ),
          if (_errorMotivo != null) Text(_errorMotivo!, style: AppTypography.bodySmall(color: nc.error)),
          if (_ayuda[motivo] != null) Text(_ayuda[motivo]!, style: AppTypography.bodySmall(color: nc.textSecondary)),
          if (!cancelar) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _que,
              maxLength: Limites.descripcionReclamo,
              minLines: 2,
              maxLines: 5,
              enabled: !_enviando,
              decoration: InputDecoration(
                labelText: opcional ? 'Cuéntanos qué pasó (opcional)' : 'Cuéntanos qué pasó',
                errorText: _errorQue,
              ),
            ),
            ElegirFotos(
              maximo: _maxFotos,
              fotos: _fotos,
              habilitado: !_enviando,
              onCambio: (fotos) => setState(() => _fotos = fotos),
            ),
          ],
          const SizedBox(height: 8),
          NcPrimaryButton(
            label: cancelar ? 'Pedir la cancelación' : 'Enviar',
            loading: _enviando,
            onPressed: _enviando ? null : _enviar,
          ),
          TextButton(
            onPressed: _enviando ? null : () => setState(() => _abierto = false),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }
}
