import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../profile/presentation/screens/following_screen/following_tile.dart';
import '../providers/artist_directory_provider.dart';
import 'artists_screen/artistas_buscador.dart';
import '../../../../core/router/secciones.dart';

/// Directorio de artistas: paginado (20 en 20) y con búsqueda en el servidor.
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

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final state = ref.watch(artistDirectoryProvider);
    final notifier = ref.read(artistDirectoryProvider.notifier);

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
        message: 'Prueba con otro nombre, disciplina o ciudad.',
        actionLabel: state.search.isEmpty ? null : 'Ver todos',
        onAction: state.search.isEmpty ? null : _limpiar,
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
            const NcPestanasSeccion(pestanas: kPestanasArtistas, actual: '/artists'),
            Expanded(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: ArtistasBuscador(
                      controller: _searchCtrl,
                      onChanged: _buscar,
                      onClear: _limpiar,
                    ),
                  ),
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
