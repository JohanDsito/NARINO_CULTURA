import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/providers/user_role_provider.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../artworks/domain/artwork_model.dart';
import '../../../artworks/presentation/providers/artwork_provider.dart';
import '../../../artworks/presentation/screens/catalog_screen/artwork_card.dart';
import '../../domain/marketplace_state.dart';
import '../providers/cart_provider.dart';
import '../providers/favorites_provider.dart';
import 'marketplace_screen/tienda_banner.dart';
import '../../../../core/router/secciones.dart';
import '../../../../core/providers/guardar_un_rato.dart';

/// Obras a la venta. Usa su propia consulta (`status=DISPONIBLE`) para no
/// reiniciar los filtros del Catálogo, que antes compartía estado.
final tiendaObrasProvider = FutureProvider.autoDispose<List<ArtworkModel>>((
  ref,
) async {
  ref.guardarPor(kGuardarListas);
  return ref.read(artworkRepositoryProvider).getDisponibles();
});

/// Tienda (acento naranja: artesanos y marketplace).
class MarketplaceScreen extends ConsumerStatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  ConsumerState<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends ConsumerState<MarketplaceScreen> {
  @override
  void initState() {
    super.initState();
    // Si la lista quedó guardada se ve al instante y se actualiza en segundo plano
    final guardada = ref.exists(tiendaObrasProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (guardada) ref.invalidate(tiendaObrasProvider);
      ref.read(cartProvider.notifier).loadCart();
      if (ref.read(favoritesProvider).status == MarketplaceStatus.initial) {
        ref.read(favoritesProvider.notifier).loadFavorites();
      }
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(tiendaObrasProvider);
    await Future.wait([
      ref.read(tiendaObrasProvider.future).catchError((_) => <ArtworkModel>[]),
      ref.read(cartProvider.notifier).loadCart(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final obras = ref.watch(tiendaObrasProvider);
    final carrito = ref.watch(cartProvider.select((s) => s.itemCount));
    final role = ref.watch(currentUserRoleProvider).valueOrNull;
    final cabecera =
        MediaQuery.paddingOf(context).top + NcGlassHeader.contentHeight;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: NcGlassHeader(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ARTESANOS & MARKETPLACE',
              style: AppTypography.caption(
                color: nc.tienda.ink,
              ).copyWith(letterSpacing: 0.8),
            ),
            const SizedBox(height: 2),
            Text(
              'Tienda',
              style: AppTypography.displaySemiBold(color: nc.textPrimary),
            ),
          ],
        ),
        actions: [
          // V-0035: el administrador modera la tienda; no compra ni guarda favoritos
          if (role != 'admin')
            NcIconButton(
              icon: Icons.favorite_border_rounded,
              tooltip: 'Favoritos',
              onPressed: () => context.push('/marketplace/favorites'),
            ),
          if (role != null && role != 'admin')
            NcIconButton(
              icon: Icons.shopping_bag_outlined,
              tooltip: 'Carrito',
              badge: carrito,
              onPressed: () => context.push('/marketplace/cart'),
            ),
        ],
      ),
      body: Column(
        children: [
          // Debajo del encabezado de vidrio; la lista empieza bajo las pestañas
          SizedBox(height: cabecera),
          const NcPestanasSeccion(pestanas: kPestanasTienda, actual: '/marketplace'),
          Expanded(
            child: RefreshIndicator(
                            onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  if (role != 'admin')
                    SliverToBoxAdapter(
                      child: TiendaBanner(esArtista: role == 'artista'),
                    ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Disponibles ahora',
                              style: AppTypography.displayBold(
                                color: nc.textPrimary,
                              ),
                            ),
                          ),
                          if (obras.valueOrNull != null)
                            Text(
                              '${obras.valueOrNull!.length} obras',
                              style: AppTypography.labelMedium(
                                color: nc.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  ...obras.when(
                    loading: () => [
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      ),
                    ],
                    error: (e, _) => [
                      SliverToBoxAdapter(
                        child: NcEmptyState(
                          icon: Icons.cloud_off_rounded,
                          accent: nc.tomateA,
                          title: 'No pudimos cargar la tienda',
                          message: e.toString(),
                          actionLabel: 'Reintentar',
                          onAction: () => ref.invalidate(tiendaObrasProvider),
                        ),
                      ),
                    ],
                    data: (list) => list.isEmpty
                        ? [
                            SliverToBoxAdapter(
                              child: NcEmptyState(
                                icon: Icons.storefront_outlined,
                                accent: nc.tienda,
                                title: 'La tienda está por abrir',
                                message:
                                    'Aún no hay obras a la venta. Vuelve pronto '
                                    'o explora el catálogo completo.',
                                actionLabel: 'Ver catálogo',
                                onAction: () => context.go('/catalog'),
                              ),
                            ),
                          ]
                        : [
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              sliver: SliverGrid(
                                gridDelegate: ncArtworkGridDelegate,
                                delegate: SliverChildBuilderDelegate(
                                  (_, i) =>
                                      CatalogArtworkCard(artwork: list[i]),
                                  childCount: list.length,
                                ),
                              ),
                            ),
                          ],
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
