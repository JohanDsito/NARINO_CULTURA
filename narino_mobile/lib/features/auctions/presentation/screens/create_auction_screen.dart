import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/network/faltan_datos_para_vender.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../artworks/domain/artwork_model.dart';
import '../../../shipping/presentation/widgets/aviso_faltan_datos_para_vender.dart';
import '../../domain/auction_model.dart';
import '../providers/auctions_provider.dart';
import 'create_auction_screen/obra_subasta_opcion.dart';
import '../../../../core/constants/limites.dart';

const _duraciones = [1, 3, 7, 14, 30];
const _meses = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

String _fecha(DateTime d) =>
    '${d.day} ${_meses[d.month - 1]} · ${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

/// Abrir una subasta con una obra disponible (acento oro). Con [subasta]
/// edita una subasta PENDIENTE: la obra no se cambia, solo precio y fechas.
class CreateAuctionScreen extends ConsumerStatefulWidget {
  const CreateAuctionScreen({super.key, this.subasta});

  final AuctionModel? subasta;

  @override
  ConsumerState<CreateAuctionScreen> createState() =>
      _CreateAuctionScreenState();
}

class _CreateAuctionScreenState extends ConsumerState<CreateAuctionScreen> {
  final _precioCtrl = TextEditingController();
  ArtworkModel? _obra;
  /// Días elegidos. Al editar parte en `null`: la duración no cambia hasta que se elige otra.
  int? _dias = 7;
  late DateTime _inicio = _manana18();
  bool _isSubmitting = false;
  String? _error;

  /// El backend no dejó abrir la subasta: al artista le faltan datos para vender (V-0037).
  FaltanDatosParaVender? _faltanDatos;

  bool get _editando => widget.subasta != null;

  /// Duración exacta de la subasta que se edita (puede no ser de días enteros).
  Duration get _duracionOriginal =>
      widget.subasta!.fechaCierre.difference(widget.subasta!.fechaInicio);

  DateTime get _fin =>
      _inicio.add(_dias == null ? _duracionOriginal : Duration(days: _dias!));

  static String _textoDuracion(Duration d) {
    if (d.inHours >= 24 && d.inHours % 24 == 0) {
      return d.inDays == 1 ? '1 día' : '${d.inDays} días';
    }
    return '${d.inHours} h';
  }

  @override
  void initState() {
    super.initState();
    final s = widget.subasta;
    if (s == null) return;
    _precioCtrl.text = s.precioBase.toStringAsFixed(0);
    _inicio = s.fechaInicio;
    _dias = null;
  }

  static DateTime _manana18() {
    final n = DateTime.now().add(const Duration(days: 1));
    return DateTime(n.year, n.month, n.day, 18);
  }

  @override
  void dispose() {
    _precioCtrl.dispose();
    super.dispose();
  }

  Future<void> _elegirInicio() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _inicio.isBefore(now) ? now : _inicio,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_inicio),
    );
    // Se puede salir con el selector abierto (sesión expirada, notificación).
    if (!mounted) return;
    setState(() => _inicio = DateTime(date.year, date.month, date.day,
        time?.hour ?? _inicio.hour, time?.minute ?? _inicio.minute));
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    final precio = double.tryParse(_precioCtrl.text.trim()) ?? 0;
    final faltan = <String>[
      if (!_editando && _obra == null) 'elige una obra',
      if (precio <= 0) 'escribe un precio base',
    ];
    if (faltan.isNotEmpty) {
      setState(() => _error = 'Para continuar, ${faltan.join(' y ')}.');
      return;
    }
    // Más de 10 dígitos enteros el backend no lo guarda (mismo texto que la web).
    if (precio > Limites.montoMaximo) {
      setState(() => _error = Limites.mensajePrecioBaseMaximo);
      return;
    }
    setState(() {
      _isSubmitting = true;
      _error = null;
      _faltanDatos = null;
    });
    try {
      if (_editando) {
        // Solo se manda lo que cambió: editar el precio no toca las fechas.
        final inicioCambio =
            !_inicio.isAtSameMomentAs(widget.subasta!.fechaInicio);
        await ref.read(auctionsRepositoryProvider).updateAuction(
              id: widget.subasta!.id,
              precioBase: precio,
              fechaInicio: inicioCambio ? _inicio : null,
              fechaFin: (inicioCambio || _dias != null) ? _fin : null,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Guardamos los cambios de tu subasta.')));
        context.pop();
        return;
      }
      final auction = await ref.read(auctionsRepositoryProvider).createAuction(
            obraId: _obra!.id,
            precioBase: precio,
            duracionDias: _dias!,
            fechaInicio: _inicio,
          );
      if (!mounted) return;
      // El backend deja la subasta PENDIENTE hasta que un admin la apruebe.
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Subasta enviada. Saldrá en vivo cuando un '
            'administrador la apruebe.'),
      ));
      context.go('/auctions/${auction.id}');
    } on FaltanDatosParaVender catch (e) {
      if (mounted) setState(() => _faltanDatos = e);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final obrasAsync = ref.watch(myArtworksForAuctionProvider);
    final fin = _fin;

    Widget titulo(String t, {String? hint}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t,
                  style: AppTypography.labelSemiBold(color: nc.textPrimary)),
              if (hint != null)
                Text(hint,
                    style: AppTypography.bodySmall(color: nc.textSecondary)),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Cerrar',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        title: Text(_editando ? 'Editar subasta' : 'Abrir subasta'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
        children: [
          // ── Obra ──
          if (_editando)
            NcCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titulo('Obra de la subasta',
                      hint: 'La obra no se puede cambiar. Si te equivocaste, '
                          'cancela la subasta y abre otra.'),
                  Text(widget.subasta!.obraTitulo,
                      style: AppTypography.labelSemiBold(
                          color: nc.textPrimary)),
                ],
              ),
            )
          else
            NcCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                titulo('¿Qué obra vas a subastar?',
                    hint: 'Solo aparecen tus obras disponibles.'),
                obrasAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => NcBanner.error(context, e.toString()),
                  data: (list) {
                    if (list.isEmpty) {
                      return NcBanner(
                        accent: nc.oroA,
                        message: 'No tienes obras disponibles para subastar. '
                            'Publica una primero desde "Mis obras".',
                      );
                    }
                    return SizedBox(
                      height: 176,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => ObraSubastaOpcion(
                          obra: list[i],
                          selected: _obra?.id == list[i].id,
                          onTap: () => setState(() {
                            _obra = list[i];
                            if (_precioCtrl.text.isEmpty &&
                                list[i].precio != null) {
                              _precioCtrl.text =
                                  list[i].precio!.toStringAsFixed(0);
                            }
                          }),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Precio ──
          NcCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                titulo('Precio base',
                    hint: 'Las pujas empiezan desde aquí. Puedes usar el '
                        'precio de la obra como referencia.'),
                TextField(
                  controller: _precioCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Precio base',
                    prefixText: r'$ ',
                    suffixText: 'COP',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Tiempo ──
          NcCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                titulo('¿Cuándo y por cuánto tiempo?'),
                OutlinedButton.icon(
                  onPressed: _elegirInicio,
                  icon: const Icon(Icons.event_rounded),
                  label: Text('Empieza: ${_fecha(_inicio)}'),
                ),
                const SizedBox(height: 14),
                Text('Duración',
                    style: AppTypography.labelMedium(color: nc.textSecondary)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final d in _duraciones)
                      ChoiceChip(
                        label: Text(d == 1 ? '1 día' : '$d días'),
                        selected: _dias == d,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _dias = d),
                        selectedColor: nc.subastas.fill,
                        side: BorderSide(
                            color: _dias == d ? nc.subastas.fill : nc.border),
                        labelStyle: AppTypography.labelMedium(
                          color:
                              _dias == d ? nc.subastas.onFill : nc.textPrimary,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
                if (_editando && _dias == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                        'Duración actual: ${_textoDuracion(_duracionOriginal)}. '
                        'Elige otra solo si quieres cambiarla.',
                        style: AppTypography.bodySmall(color: nc.textSecondary)),
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.flag_outlined, size: 18, color: nc.subastas.ink),
                    const SizedBox(width: 8),
                    Text('Termina: ${_fecha(fin)}',
                        style:
                            AppTypography.labelSemiBold(color: nc.subastas.ink)
                                .copyWith(fontSize: 14)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          NcBanner(
            accent: nc.azulA,
            icon: Icons.verified_outlined,
            message:
                'Un administrador revisa cada subasta antes de publicarla. '
                'Te avisaremos cuando salga en vivo.',
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            NcBanner.error(context, _error!),
          ],
          if (_faltanDatos != null) ...[
            const SizedBox(height: 12),
            AvisoFaltanDatosParaVender(error: _faltanDatos!),
          ],
        ],
      ),
      bottomNavigationBar: NcGlassBottomBar(
        child: NcPrimaryButton(
          label: _editando ? 'Guardar cambios' : 'Enviar a revisión',
          icon: _editando ? Icons.check_rounded : Icons.gavel_rounded,
          loading: _isSubmitting,
          onPressed: _submit,
        ),
      ),
    );
  }
}
