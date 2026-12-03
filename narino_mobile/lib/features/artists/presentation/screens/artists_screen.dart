import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/directorio/definicion_filtros.dart';
import '../../../../shared/directorio/filtro_desplegable.dart';
import '../../../../shared/directorio/filtros_directorio_barra.dart';
import '../../../../shared/directorio/filtros_directorio_sheet.dart';
import '../../../../shared/directorio/opcion_filtro.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../profile/presentation/screens/following_screen/following_tile.dart';
import '../providers/artist_directory_provider.dart';
import 'artists_screen/artistas_buscador.dart';
import '../../../../core/router/secciones.dart';

/// Los filtros del directorio (V-0034), con los valores que da el servidor.
DefinicionFiltros definicionFiltrosArtistas(OpcionesFiltroArtistas o) =>
    DefinicionFiltros(
      desplegables: [
        FiltroDesplegable(
          clave: 'discipline',
          etiqueta: 'Disciplina',
          todos: 'Todas',
          opciones: [for (final v in o.disciplinas) OpcionFiltro.igual(v)],
        ),
        FiltroDesplegable(
          clave: 'city',
          etiqueta: 'Ciudad',
          todos: 'Todas',
          opciones: [for (final v in o.ciudades) OpcionFiltro.igual(v)],
        ),
        FiltroDesplegable(
          clave: 'service',
          etiqueta: 'Oficio',
          todos: 'Todos',
          opciones: [for (final v in o.oficios) OpcionFiltro.igual(v)],
        ),
      ],
      claveInterruptor: 'endorsed',
      etiquetaInterruptor: 'Con respaldo de Corpocarnaval',
      ordenes: const [
        OpcionFiltro('', 'Más recientes'),
        OpcionFiltro('artistic_name', 'Nombre (A–Z)'),
        OpcionFiltro('-followers_count', 'Más seguidos'),
      ],
    );

/// Directorio de artistas: paginado (20 en 20), con búsqueda y filtros en el servidor. Al volver del perfil de un
/// artista, la búsqueda y los filtros siguen ahí: la pantalla no se desmonta.
class ArtistsScreen extends ConsumerStatefulWidget {
  const ArtistsScreen({super.key});

  @override
  ConsumerState<ArtistsScreen> createState() => _ArtistsScreenState();
}

class _ArtistsScreenState extends ConsumerState<ArtistsScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Busca al dejar de escribir (no una petición por letra).
  void _buscar(String v) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 450),
      () => ref.read(artistDirectoryProvider.notifier).setSearch(v.trim()),
    );
  }

  void _limpiar() {
    _searchCtrl.clear();
    _debounce?.cancel();
    setState(() {});
    ref.read(artistDirectoryProvider.notifier).setSearch('');
  }

  void _verTodos() {
    _searchCtrl.clear();
    _debounce?.cancel();
    setState(() {});
    ref.read(artistDirectoryProvider.notifier).verTodos();
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final state = ref.watch(artistDirectoryProvider);
    final notifier = ref.read(artistDirectoryProvider.notifier);
    final definicion = definicionFiltrosArtistas(
        ref.watch(artistFilterOptionsProvider).valueOrNull ??
            const OpcionesFiltroArtistas());
    final filtrando = state.search.isNotEmpty || !state.filtros.vacio;

    final Widget cuerpo;
    if (state.isLoading && state.artists.isEmpty) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (state.hasError && state.artists.isEmpty) {
      cuerpo = NcEmptyState(
        icon: Icons.cloud_off_rounded,
        accent: nc.tomateA,
        title: 'No pudimos cargar los artistas',
        message: state.errorMessage!,
        actionLabel: 'Reintentar',
        onAction: notifier.load,
      );
    } else if (state.artists.isEmpty) {
      cuerpo = NcEmptyState(
        icon: Icons.person_search_outlined,
        accent: nc.catalogo,
        title: 'No encontramos artistas',
        message: state.filtros.activos > 0
            ? 'Prueba con otros filtros o quítalos.'
            : 'Prueba con otro nombre, disciplina o ciudad.',
        actionLabel: filtrando ? 'Ver todos' : null,
        onAction: filtrando ? _verTodos : null,
      );
    } else {
      cuerpo = NotificationListener<ScrollNotification>(
        // A unas 2 tarjetas del final se pide la página siguiente.
        onNotification: (n) {
          // Tras un fallo no se reintenta solo: la persona toca "Reintentar".
          if (n.metrics.axis == Axis.vertical &&
              n.metrics.extentAfter < 400 &&
              !ref.read(artistDirectoryProvider).hasError) {
            notifier.loadMore();
          }
          return false;
        },
        child: RefreshIndicator(
          onRefresh: notifier.load,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: state.artists.length + 2,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    state.total == 1 ? '1 artista' : '${state.total} artistas',
                    style: AppTypography.labelMedium(color: nc.textSecondary),
                  ),
                );
              }
              if (i == state.artists.length + 1) return _pie(state, notifier);
              return FollowingTile(perfil: state.artists[i - 1]);
            },
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        context.canPop() ? context.pop() : context.go('/catalog');
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CREADORES DE NARIÑO',
                style: AppTypography.caption(
                  color: nc.catalogo.ink,
                ).copyWith(letterSpacing: 0.8),
              ),
              const Text('Artistas'),
            ],
          ),
        ),
        body: Column(
          children: [
            const NcPestanasSeccion(
                pestanas: kPestanasArtistas, actual: '/artists'),
            Expanded(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: ArtistasBuscador(
                      controller: _searchCtrl,
                      onChanged: _buscar,
                      onClear: _limpiar,
                    ),
                  ),
                  FiltrosDirectorioBarra(
                    definicion: definicion,
                    filtros: state.filtros,
                    accent: nc.catalogo,
                    onAbrir: () => FiltrosDirectorioSheet.abrir(
                      context,
                      definicion: definicion,
                      filtros: state.filtros,
                      accent: nc.catalogo,
                      onAplicar: notifier.setFiltros,
                    ),
                    onCambiar: notifier.setFiltros,
                  ),
                  const SizedBox(height: 8),
                  Expanded(child: cuerpo),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Fin de la lista: indicador mientras carga la siguiente página o error con reintento.
  Widget _pie(ArtistDirectoryState state, ArtistDirectoryNotifier notifier) {
    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.hasError) {
      return Center(
        child: TextButton.icon(
          onPressed: notifier.loadMore,
          icon: const Icon(Icons.refresh_rounded),
          label: Text('${state.errorMessage} Reintentar'),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}
