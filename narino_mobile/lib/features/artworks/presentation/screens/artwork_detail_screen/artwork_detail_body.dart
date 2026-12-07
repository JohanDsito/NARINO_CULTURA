import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/providers/user_role_provider.dart';
import '../../../../marketplace/domain/marketplace_state.dart';
import '../../../../marketplace/presentation/providers/favorites_provider.dart';
import '../../../../profile/presentation/providers/profile_provider.dart';
import '../../../domain/artwork_as_favorite.dart';
import '../../../domain/artwork_model.dart';
import '../../providers/artwork_provider.dart';
import '../../providers/mejora_ia_provider.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../../../shared/widgets/dialogs/confirmar_accion.dart';
import 'artwork_share_sheet.dart';
import 'detail_sections.dart';
import 'mejorar_descripcion_ia.dart';
import 'sugerencia_ia.dart';
import 'gallery_header.dart';
import 'zoom_gallery.dart';

// ─── Constantes ──────────────────────────────────────────────────────────────

const _kHeaderHeight = 420.0;

// ─── Cuerpo principal ─────────────────────────────────────────────────────────

class ArtworkDetailBody extends ConsumerStatefulWidget {
  const ArtworkDetailBody({super.key, required this.artwork});

  final ArtworkModel artwork;

  @override
  ConsumerState<ArtworkDetailBody> createState() => _ArtworkDetailBodyState();
}

class _ArtworkDetailBodyState extends ConsumerState<ArtworkDetailBody>
    with SingleTickerProviderStateMixin {
  late ArtworkModel _artwork = widget.artwork;
  int _imagenActiva = 0;
  bool _perfilPedido = false;
  late final AnimationController _favAnimController;
  late final Animation<double> _favScale;

  @override
  void initState() {
    super.initState();
    _favAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _favScale = Tween<double>(begin: 1, end: 1.3).animate(
      CurvedAnimation(parent: _favAnimController, curve: Curves.easeOutBack),
    );

    // El corazón sale de favoritesProvider (el catálogo no trae es_favorito):
    // si aún no se cargaron los favoritos, se cargan ahora.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(favoritesProvider).status == MarketplaceStatus.initial) {
        ref.read(favoritesProvider.notifier).loadFavorites();
      }
    });
  }

  @override
  void didUpdateWidget(ArtworkDetailBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artwork != widget.artwork) _artwork = widget.artwork;
  }

  @override
  void dispose() {
    _favAnimController.dispose();
    super.dispose();
  }

  // ─── Acciones ───────────────────────────────────────────────────────────────

  void _toggleFavorito() {
    HapticFeedback.lightImpact();
    _favAnimController.forward().then((_) => _favAnimController.reverse());

    // El provider cambia el corazón al instante y lo revierte si falla.
    ref.read(favoritesProvider.notifier).toggleFavorite(
          _artwork.id,
          favorito: _artwork.toFavorite(),
        );
  }

  Future<void> _openZoom(BuildContext context) async {
    final images = _artwork.imagenes;
    if (images.isEmpty) return;

    final controller = PageController(initialPage: _imagenActiva);
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (context) => ZoomGallery(
        images: images,
        controller: controller,
        initialIndex: _imagenActiva,
        onPageChanged: (i) => setState(() => _imagenActiva = i),
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) => confirmarAccion(
        context,
        titulo: '¿Eliminar esta obra?',
        mensaje: 'Dejará de aparecer en el catálogo. Esta acción no se puede '
            'deshacer.',
        confirmar: 'Eliminar',
        peligro: true,
      );

  Future<void> _mejorarDescripcion() async {
    final r = await ref
        .read(mejoraIaProvider(_artwork.id).notifier)
        .mejorar(_artwork);
    // `null`: ya había una mejora en curso, esa llamada es la que avisa.
    if (!mounted || r == null) return;
    final obra = r.obra;
    if (obra != null) setState(() => _artwork = obra);
    // La sugerida no reemplaza la descripción (#S2): queda para revisarla
    _avisar(r.error ??
        (obra!.tieneSugerencia
            ? 'Te sugerimos una descripción: revísala antes de usarla.'
            : 'La IA no encontró una descripción distinta a la tuya.'));
  }

  Future<void> _decidirSugerencia({required bool usar}) async {
    final r = await ref
        .read(mejoraIaProvider(_artwork.id).notifier)
        .decidir(_artwork, usar: usar);
    if (!mounted || r == null) return;
    final obra = r.obra;
    if (obra != null) setState(() => _artwork = obra);
    _avisar(r.error ??
        (usar
            ? 'Ahora es la descripción de tu obra.'
            : 'Descartamos la sugerencia.'));
  }

  void _avisar(String mensaje) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  // ─── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final artwork = _artwork;
    final role = ref.watch(currentUserRoleProvider).value;
    // La obra trae el slug del artista; se compara con el perfil propio.
    final mySlug =
        role == 'artista' ? ref.watch(profileProvider).profile?.id : null;
    if (role == 'artista' && mySlug == null && !_perfilPedido) {
      _perfilPedido = true;
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => ref.read(profileProvider.notifier).loadMyProfile());
    }
    final esDueno =
        mySlug != null && mySlug.isNotEmpty && mySlug == artwork.artistaSlug;
    final canManage = role == 'admin' || esDueno;

    final nc = context.nc;
    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            _buildSliverAppBar(context, artwork, canManage),
            // Hoja con esquinas redondeadas que se monta sobre la imagen.
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.zero,
                child: Container(
                  color: nc.bg,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 140),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DetailHeader(artwork: artwork),
                      const SizedBox(height: 22),
                      ArtistTile(artwork: artwork),
                      // En público, solo la descripción del artista (#S2)
                      if (artwork.descripcion.isNotEmpty) ...[
                        const SizedBox(height: 26),
                        DescriptionBlock(text: artwork.descripcion),
                      ],
                      if (esDueno && artwork.tieneSugerencia) ...[
                        const SizedBox(height: 16),
                        SugerenciaIa(
                          texto: artwork.aiDescription,
                          ocupado: ref.watch(mejoraIaProvider(artwork.id)),
                          onUsar: () => _decidirSugerencia(usar: true),
                          onDescartar: () => _decidirSugerencia(usar: false),
                        ),
                      ],
                      if (esDueno && artwork.isDisponible) ...[
                        const SizedBox(height: 16),
                        MejorarDescripcionIa(
                          cargando: ref.watch(mejoraIaProvider(artwork.id)),
                          onPressed: _mejorarDescripcion,
                        ),
                      ],
                      const SizedBox(height: 26),
                      FactsGrid(artwork: artwork),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: DetailActionBar(
            artwork: artwork,
            canManage: canManage,
            isLoggedIn: role != null,
          ),
        ),
      ],
    );
  }

  Widget _buildSliverAppBar(
    BuildContext context,
    ArtworkModel artwork,
    bool canManage,
  ) {
    final nc = context.nc;
    final esFavorito = ref.watch(favoritesProvider).isFavorite(artwork.id);
    return SliverAppBar(
      expandedHeight: _kHeaderHeight,
      pinned: true,
      stretch: true,
      backgroundColor: nc.bg,
      surfaceTintColor: Colors.transparent,
      shape: const Border(),
      automaticallyImplyLeading: false,
      leadingWidth: 64,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Center(
          child: GlassCircleButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Volver',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      actions: [
        ScaleTransition(
          scale: _favScale,
          child: GlassCircleButton(
            icon: esFavorito
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            color: esFavorito ? nc.magenta : Colors.white,
            tooltip:
                esFavorito ? 'Quitar de favoritos' : 'Agregar a favoritos',
            onPressed: _toggleFavorito,
          ),
        ),
        const SizedBox(width: 8),
        GlassCircleButton(
          icon: Icons.ios_share_rounded,
          tooltip: 'Compartir',
          onPressed: () => mostrarCompartirObra(context, artwork),
        ),
        if (canManage) ...[
          const SizedBox(width: 8),
          GlassCircleButton(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Eliminar obra',
            onPressed: () async {
              final ok = await _confirmDelete(context);
              if (!ok) return;
              final deleted = await ref
                  .read(artworkProvider.notifier)
                  .deleteArtwork(artwork.id);
              if (!context.mounted) return;
              if (deleted) {
                context.pop();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No se pudo eliminar la obra.')),
                );
              }
            },
          ),
        ],
        const SizedBox(width: 12),
      ],
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground],
        background: Stack(
          fit: StackFit.expand,
          children: [
            GalleryHeader(
              artwork: artwork,
              imagenActiva: _imagenActiva,
              onTap: () => _openZoom(context),
              onDotTap: (i) => setState(() => _imagenActiva = i),
            ),
            // Borde redondeado de la "hoja" de contenido sobre la imagen.
            Positioned(
              left: 0,
              right: 0,
              bottom: -1,
              child: Container(
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: nc.bg,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: const NcSerpentina(width: 44),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
