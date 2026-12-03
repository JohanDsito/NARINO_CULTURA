import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../../core/providers/user_role_provider.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/event_model.dart';
import '../../providers/events_provider.dart';
import '../../widgets/eventos_ui.dart';
import '../../../../../shared/widgets/dialogs/confirmar_accion.dart';
import 'acciones_organizador.dart';
import 'evento_organiza.dart';
import 'event_info_tile.dart';
import 'evento_app_bar.dart';
import 'evento_etiquetas.dart';
import 'evento_mapa.dart';

const _eventBaseUrl = 'https://narinocultura.com/eventos';

/// Detalle de un evento: datos, mapa, compartir e inscripción. Quien lo organiza, además, lo edita o lo borra.
class EventDetailView extends ConsumerStatefulWidget {
  const EventDetailView({super.key, required this.event});

  final EventModel event;

  @override
  ConsumerState<EventDetailView> createState() => _EventDetailViewState();
}

class _EventDetailViewState extends ConsumerState<EventDetailView> {
  late bool _inscrito = widget.event.estaSuscrito;
  bool _loading = false;
  bool _borrando = false;

  String get _url => '$_eventBaseUrl/${widget.event.id}';

  @override
  void didUpdateWidget(covariant EventDetailView anterior) {
    super.didUpdateWidget(anterior);
    // Llegó el evento otra vez del servidor (p. ej. tras inscribirse): manda lo que dice el servidor
    if (anterior.event.estaSuscrito != widget.event.estaSuscrito) _inscrito = widget.event.estaSuscrito;
  }

  /// Deja la inscripción como quedó en el servidor y descarta la copia guardada del evento: al salir y volver a
  /// entrar, la pantalla la vuelve a pedir y ya no muestra el estado de antes.
  void _marcarInscrito(bool inscrito) {
    setState(() => _inscrito = inscrito);
    ref.invalidate(eventDetailProvider(widget.event.id));
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _compartir() async {
    final e = widget.event;
    await Share.share('${e.nombre} — ${fechaLarga(e)} en ${e.lugar}.\n'
        'Míralo en Nariño Cultura: $_url');
  }

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: _url));
    if (mounted) _snack('Enlace copiado');
  }

  Future<void> _abrirMapa() async {
    final e = widget.event;
    final q = (e.latitud != null && e.longitud != null)
        ? '${e.latitud},${e.longitud}'
        : Uri.encodeComponent(e.lugar);
    final ok = await launchUrl(
      Uri.parse('https://www.google.com/maps/search/?api=1&query=$q'),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) _snack('No se pudo abrir el mapa.');
  }

  Future<void> _comprarEntradas() async {
    // Solo http(s): con otro esquema (p. ej. `intent:` en Android) no se abre nada.
    final uri = Uri.tryParse(widget.event.ticketUrl!);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      _snack('El enlace de las entradas no es válido.');
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) _snack('No se pudo abrir el enlace de las entradas.');
  }

  Future<void> _cancelar() async {
    final ok = await confirmarAccion(
      context,
      titulo: '¿Cancelar tu inscripción?',
      mensaje: 'Dejarás de recibir el recordatorio de este evento. Puedes '
          'volver a inscribirte cuando quieras.',
      cancelar: 'Mantenerla',
      confirmar: 'Sí, cancelar',
    );
    if (!ok || !mounted) return;
    setState(() => _loading = true);
    try {
      await ref
          .read(eventsRepositoryProvider)
          .unregisterFromEvent(widget.event.id);
      if (!mounted) return;
      _marcarInscrito(false);
      _snack('Cancelaste tu inscripción.');
    } catch (e) {
      final msg = e.toString();
      // Si ya no estaba inscrita, el estado real es "no inscrita".
      if (msg.toLowerCase().contains('no estás inscrito')) {
        if (mounted) _marcarInscrito(false);
      }
      _snack(msg);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _inscribirme() async {
    setState(() => _loading = true);
    try {
      await ref.read(eventsRepositoryProvider).registerToEvent(widget.event.id);
      if (!mounted) return;
      _marcarInscrito(true);
      HapticFeedback.mediumImpact();
      _snack('¡Listo! Te avisaremos antes del evento.');
    } catch (e) {
      final msg = e.toString();
      if (msg.toLowerCase().contains('ya estás inscrito')) {
        if (mounted) _marcarInscrito(true);
        _snack('Ya estabas inscrito en este evento.');
      } else {
        _snack(msg);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _editar() =>
      context.push('/events/${widget.event.id}/edit', extra: widget.event);

  Future<void> _borrar() async {
    final ok = await confirmarAccion(
      context,
      titulo: '¿Borrar este evento?',
      mensaje: 'Se quita del calendario y las personas inscritas dejan de '
          'verlo. Esto no se puede deshacer.',
      cancelar: 'Mantenerlo',
      confirmar: 'Sí, borrar',
      peligro: true,
    );
    if (!ok || !mounted) return;
    setState(() => _borrando = true);
    final borrado =
        await ref.read(eventsProvider.notifier).borrarEvento(widget.event.id);
    if (!mounted) return;
    if (borrado) {
      _snack('Evento borrado.');
      context.go('/events');
      return;
    }
    setState(() => _borrando = false);
    _snack(ref.read(eventsProvider).errorMessage ??
        'No se pudo borrar el evento.');
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final e = widget.event;
    final logueado = ref.watch(currentUserRoleProvider).valueOrNull != null;
    final miId = ref.watch(currentUserIdProvider).valueOrNull;
    final soyOrganizador = miId != null && e.organizadorId == miId;
    final coords = e.latitud != null && e.longitud != null;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          EventoAppBar(
            event: e,
            onCopiar: _copiar,
            onCompartir: _compartir,
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverList.list(children: [
              EventoEtiquetas(event: e),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: Text(e.nombre,
                    style: AppTypography.displayBlack(color: nc.textPrimary)
                        .copyWith(fontSize: 28, height: 1.12)),
              ),
              if (soyOrganizador) ...[
                const SizedBox(height: 16),
                AccionesOrganizador(
                  publicado: e.publicado,
                  onEditar: _editar,
                  onBorrar: _borrar,
                  borrando: _borrando,
                ),
              ],
              const SizedBox(height: 20),
              EventInfoTile(
                icon: Icons.event_rounded,
                accent: nc.eventos,
                titulo: 'Cuándo',
                texto: fechaLarga(e),
              ),
              const SizedBox(height: 10),
              EventInfoTile(
                icon: Icons.place_outlined,
                accent: nc.naranjaA,
                titulo: 'Dónde',
                texto: e.lugar,
                accion: 'Abrir en el mapa',
                onAccion: _abrirMapa,
              ),
              if (e.ticketUrl != null && !e.esPasado) ...[
                const SizedBox(height: 10),
                EventInfoTile(
                  icon: Icons.confirmation_number_outlined,
                  accent: nc.tienda,
                  titulo: 'Entradas',
                  texto: Uri.tryParse(e.ticketUrl!)?.host ?? e.ticketUrl!,
                  accion: 'Comprar entradas',
                  onAccion: _comprarEntradas,
                ),
              ],
              if (e.artistasRelacionados.isNotEmpty) ...[
                const SizedBox(height: 10),
                EventInfoTile(
                  icon: Icons.groups_outlined,
                  accent: nc.musica,
                  titulo: 'Con',
                  texto: e.artistasRelacionados.join(', '),
                ),
              ],
              if (e.organizador != null && e.organizador!.nombre.isNotEmpty) ...[
                const SizedBox(height: 20),
                EventoOrganiza(organizador: e.organizador!),
              ],
              if ((e.descripcion ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 26),
                Text('Sobre el evento',
                    style:
                        AppTypography.displaySemiBold(color: nc.textPrimary)),
                const SizedBox(height: 10),
                Text(e.descripcion!.trim(),
                    style: AppTypography.bodyLarge(color: nc.textSecondary)
                        .copyWith(fontSize: 15)),
              ],
              if (coords) ...[
                const SizedBox(height: 26),
                EventoMapa(
                  latitud: e.latitud!,
                  longitud: e.longitud!,
                  onAbrir: _abrirMapa,
                ),
              ],
            ]),
          ),
        ],
      ),
      bottomNavigationBar: e.esPasado || !logueado
          ? null
          : NcGlassBottomBar(
              child: _inscrito
                  ? NcSecondaryButton(
                      label: _loading
                          ? 'Cancelando…'
                          : 'Inscrito · Cancelar inscripción',
                      icon: Icons.check_circle_rounded,
                      onPressed: _loading ? null : _cancelar,
                    )
                  : NcPrimaryButton(
                      label: 'Inscribirme y recibir recordatorio',
                      icon: Icons.notifications_active_outlined,
                      loading: _loading,
                      onPressed: _inscribirme,
                    ),
            ),
    );
  }
}
