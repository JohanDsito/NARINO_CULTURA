import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/providers/user_role_provider.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../../shared/widgets/dialogs/confirmar_accion.dart';
import '../../data/auction_ws_client.dart';
import '../../domain/auction_bid_model.dart';
import '../../domain/auction_model.dart';
import '../../domain/pujas_bloqueadas.dart';
import '../providers/auctions_provider.dart';
import '../widgets/subasta_ui.dart';
import 'auction_detail_screen/acciones_pendiente.dart';
import 'auction_detail_screen/avisos_subasta.dart';
import 'auction_detail_screen/barra_puja.dart';
import 'auction_detail_screen/marcador_subasta.dart';
import 'auction_detail_screen/pujas_en_vivo.dart';
import 'auction_detail_screen/subasta_app_bar.dart';
import '../../../../core/constants/limites.dart';

/// Detalle de subasta en tiempo real (WebSocket): precio, cuenta regresiva,
/// pujas en vivo y barra fija para pujar.
class AuctionDetailScreen extends ConsumerStatefulWidget {
  const AuctionDetailScreen({super.key, required this.auctionId, this.ws});

  final String auctionId;

  /// Inyectable para pruebas; por defecto el cliente real.
  final AuctionWsClient? ws;

  @override
  ConsumerState<AuctionDetailScreen> createState() =>
      _AuctionDetailScreenState();
}

class _AuctionDetailScreenState extends ConsumerState<AuctionDetailScreen> {
  final _bidCtrl = TextEditingController();
  late final AuctionWsClient _ws = widget.ws ?? AuctionWsClient();
  StreamSubscription<dynamic>? _wsSub;

  AuctionModel? _auction;
  bool _isLoading = true;
  bool _isBidding = false;
  bool _isCancelling = false;
  String? _error;

  /// Pujas recibidas en vivo desde que se abrió la pantalla (resalta la última).
  int _pujasEnVivo = 0;

  /// Dos subastas ganadas sin pagar (#508): se sabe al abrir una subasta en curso o por el rechazo de una puja.
  bool _pujasBloqueadas = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _bidCtrl.dispose();
    _wsSub?.cancel();
    _ws.close();
    super.dispose();
  }

  // ─── Datos y WebSocket ────────────────────────────────────────────────────

  Future<void> _load() async {
    setState(() {
      _isLoading = _auction == null;
      _error = null;
    });
    try {
      final repo = ref.read(auctionsRepositoryProvider);
      // Se pide antes de esperar: si se sale de la pantalla mientras carga, `ref` ya no se puede leer
      final miId = ref.read(currentUserIdProvider.future);
      final a = await repo.getDetail(widget.auctionId);
      final myId = await miId;
      // Solo importa en una subasta en la que se puede pujar
      final bloqueadas = myId != null &&
          myId != a.artistaId &&
          faseDe(a) == FaseSubasta.enVivo &&
          await repo.pujasBloqueadas();
      if (!mounted) return;
      setState(() {
        _auction = a;
        _isLoading = false;
        _pujasBloqueadas = bloqueadas;
      });
      await _connectWs();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _connectWs() async {
    try {
      // Al recargar (p. ej. al cerrar la subasta) no se acumulan suscripciones.
      await _wsSub?.cancel();
      await _ws.connect(widget.auctionId);
      if (!mounted) {
        // Se salió de la pantalla mientras conectaba: no dejar el canal abierto.
        await _ws.close();
        return;
      }
      _wsSub = _ws.stream?.listen(
        (msg) {
          final data = _ws.tryDecodeMessage(msg);
          if (data != null) _onMessage(data);
        },
        onError: (_) {},
        cancelOnError: false,
      );
    } catch (_) {
      // Sin tiempo real: la pantalla sigue funcionando con "deslizar para
      // actualizar".
    }
  }

  /// Mensajes: `connected`, `snapshot`, `bid_placed`, `auction_closed`.
  void _onMessage(Map<String, dynamic> data) {
    // Solo se escucha el WS tras cargar la subasta y se cierra en dispose.
    final current = _auction!;
    final type = (data['type'] ?? data['event'])?.toString();
    if (type == 'connected') return;

    double? toDouble(Object? v) =>
        v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');
    final precio = toDouble(data['current_price']) ?? toDouble(data['amount']);
    final cierre = DateTime.tryParse(data['ends_at']?.toString() ?? '');
    final status = data['status']?.toString().toLowerCase();
    final cerrada = type == 'auction_closed' ||
        (type == 'snapshot' && status != null && status != 'activa');

    var pujas = current.ultimasPujas;
    var total = current.totalPujas;
    if (type == 'bid_placed') {
      final monto = toDouble(data['amount']);
      if (monto != null) {
        pujas = [
          AuctionBidModel(
            bidderName: data['bidder_name']?.toString() ?? 'Alguien',
            amount: monto,
            createdAt: DateTime.now(),
          ),
          ...current.ultimasPujas,
        ].take(8).toList();
        total = current.totalPujas + 1;
        _pujasEnVivo++;
        HapticFeedback.selectionClick();
      }
    }

    final winner = data['winner_id']?.toString();
    setState(() {
      _auction = current.copyWith(
        precioActual: precio ?? current.precioActual,
        fechaCierre: cierre ?? current.fechaCierre,
        ultimasPujas: pujas,
        totalPujas: total,
        estado: cerrada ? 'cerrada' : (status ?? current.estado),
        ganadorId: (winner != null && winner != 'null') ? winner : null,
        pujadorLiderId: data['highest_bidder_id']?.toString() ??
            data['bidder_id']?.toString(),
      );
    });
    // Al cerrar, el detalle REST trae `payment_order_id` para el ganador.
    if (type == 'auction_closed') _load();
  }

  // ─── Pujar ────────────────────────────────────────────────────────────────

  Future<void> _placeBid() async {
    final a = _auction!; // el botón de pujar solo existe con la subasta cargada
    FocusScope.of(context).unfocus();
    final monto = double.tryParse(
        _bidCtrl.text.trim().replaceAll('.', '').replaceAll(',', '.'));
    // Regla del backend (HU-27): al menos la puja mínima, con el mismo texto.
    if (monto == null || monto < a.pujaMinima) {
      _snack('La puja mínima es ${formatCOP(a.pujaMinima)}.');
      return;
    }
    // Más de 10 dígitos enteros el backend no lo guarda (mismo texto que la web).
    if (monto > Limites.montoMaximo) {
      _snack(Limites.mensajePujaMaxima);
      return;
    }
    setState(() => _isBidding = true);
    try {
      await ref
          .read(auctionsRepositoryProvider)
          .bid(auctionId: a.id, monto: monto);
      _bidCtrl.clear();
      HapticFeedback.mediumImpact();
      _snack('¡Puja enviada por ${formatCOP(monto)}!');
      _alDiaTrasPujar(a.id);
    } catch (e) {
      if (mounted) {
        if (e is PujasBloqueadas) setState(() => _pujasBloqueadas = true);
        _snack(e.toString());
      }
    } finally {
      if (mounted) setState(() => _isBidding = false);
    }
  }

  /// Después de una puja (V-0032): la lista de subastas y «Mis subastas» muestran el precio, y el de la sala no
  /// depende de que el socket esté conectado. Si esta recarga falla, la puja igual quedó: el socket o la próxima carga
  /// traen el precio.
  Future<void> _alDiaTrasPujar(String id) async {
    ProviderScope.containerOf(context, listen: false)
      ..invalidate(auctionsProvider)
      ..invalidate(auctionHistoryProvider);
    try {
      final fresca = await ref.read(auctionsRepositoryProvider).getDetail(id);
      if (mounted) setState(() => _auction = fresca);
    } catch (_) {
      // Sin red en este momento: se queda el precio que ya mostraba
    }
  }

  // ─── Editar o cancelar (solo PENDIENTE) ──────────────────────────────────

  Future<void> _editar() async {
    final contenedor = ProviderScope.containerOf(context, listen: false);
    await context.push('/auctions/${widget.auctionId}/edit', extra: _auction);
    // "Mis subastas" debe mostrar el precio nuevo (aunque se haya salido de la pantalla).
    contenedor.invalidate(auctionHistoryProvider);
    if (mounted) await _load();
  }

  Future<void> _cancelar() async {
    final ok = await confirmarAccion(
      context,
      titulo: '¿Cancelar esta subasta?',
      mensaje: 'Se borra de la lista y tu obra sigue disponible. Después '
          'puedes abrir otra subasta cuando quieras.',
      cancelar: 'Mantenerla',
      confirmar: 'Sí, cancelar',
      peligro: true,
    );
    if (!ok || !mounted) return;
    setState(() => _isCancelling = true);
    try {
      await ref.read(auctionsRepositoryProvider).cancelAuction(widget.auctionId);
      if (!mounted) return;
      ref.invalidate(auctionHistoryProvider);
      ref.read(auctionsProvider.notifier).loadActive();
      _snack('Subasta cancelada.');
      context.go('/auctions');
    } catch (e) {
      if (mounted) {
        setState(() => _isCancelling = false);
        _snack(e.toString());
      }
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(m)));

  // ─── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final myId = ref.watch(currentUserIdProvider).valueOrNull;

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null || _auction == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Subasta')),
        body: ListView(children: [
          NcEmptyState(
            icon: Icons.cloud_off_rounded,
            accent: nc.tomateA,
            title: 'No pudimos cargar la subasta',
            message: _error ?? 'Intenta de nuevo.',
            actionLabel: 'Reintentar',
            onAction: _load,
          ),
        ]),
      );
    }

    final a = _auction!;
    final fase = faseDe(a);
    final soyVendedor = myId != null && a.artistaId == myId;
    final voyGanando = myId != null && a.pujadorLiderId == myId;
    final gane = myId != null && a.ganadorId == myId;
    // V-0035: el administrador modera la subasta, no puja
    final esAdmin = ref.watch(isAdminProvider).valueOrNull == true;
    final puedePujar = fase == FaseSubasta.enVivo && !soyVendedor && !esAdmin;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            SubastaAppBar(auction: a, fase: fase),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: SliverList.list(children: [
                Text(a.obraTitulo,
                    style: AppTypography.displayBlack(color: nc.textPrimary)
                        .copyWith(fontSize: 26, height: 1.15)),
                const SizedBox(height: 4),
                Text('de ${a.artistaNombre}',
                    style: AppTypography.bodyMedium(color: nc.textSecondary)),
                const SizedBox(height: 18),
                MarcadorSubasta(auction: a, fase: fase, voyGanando: voyGanando),
                const SizedBox(height: 16),
                AvisosSubasta(
                  auction: a,
                  fase: fase,
                  soyVendedor: soyVendedor,
                  gane: gane,
                ),
                const SizedBox(height: 8),
                PujasEnVivo(
                  pujas: a.ultimasPujas,
                  resaltar: _pujasEnVivo > 0,
                  enVivo: fase == FaseSubasta.enVivo,
                ),
              ]),
            ),
          ],
        ),
      ),
      bottomNavigationBar: puedePujar
          ? BarraPuja(
              controller: _bidCtrl,
              precioActual: a.precioActual,
              pujaMinima: a.pujaMinima,
              loading: _isBidding,
              bloqueada: _pujasBloqueadas,
              onPujar: _placeBid,
            )
          : (soyVendedor && fase == FaseSubasta.pendiente
              ? AccionesSubastaPendiente(
                  onEditar: _editar,
                  onCancelar: _cancelar,
                  cancelando: _isCancelling,
                )
              : null),
    );
  }
}
