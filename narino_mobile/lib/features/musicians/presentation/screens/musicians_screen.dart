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
import '../../domain/musician_model.dart';
import '../providers/musician_provider.dart';
import '../widgets/musica_ui.dart';
import 'musicians_screen/descubrir_banner.dart';
import 'musicians_screen/musicos_buscador.dart';
import '../../../../core/router/secciones.dart';

/// Los filtros del directorio (V-0034): los géneros y las ciudades vienen del servidor; los tipos son fijos.
DefinicionFiltros definicionFiltrosMusicos(
        List<MusicGenreModel> generos, List<String> ciudades) =>
    DefinicionFiltros(
      desplegables: [
        FiltroDesplegable(
          clave: 'genre',
          etiqueta: 'Género',
          todos: 'Todos',
          opciones: [for (final g in generos) OpcionFiltro(g.slug, g.name)],
        ),
        FiltroDesplegable(
          clave: 'city',
          etiqueta: 'Ciudad',
          todos: 'Todas',
          opciones: [for (final c in ciudades) OpcionFiltro.igual(c)],
        ),
        const FiltroDesplegable(
          clave: 'aggregation_type',
          etiqueta: 'Tipo de agrupación',
          todos: 'Todos',
          opciones: [
            OpcionFiltro('SOLISTA', 'Solistas'),
            OpcionFiltro('BANDA', 'Bandas'),
            OpcionFiltro('DJ', 'DJs'),
            OpcionFiltro('COLECTIVO', 'Colectivos'),
            OpcionFiltro('DUO', 'Dúos'),
            OpcionFiltro('TRIO', 'Tríos'),
          ],
        ),
      ],
      claveInterruptor: 'is_verified',
      etiquetaInterruptor: 'Solo verificados',
      ordenes: const [
        OpcionFiltro('', 'Más populares'),
        OpcionFiltro('-followers_count', 'Más seguidos'),
        OpcionFiltro('-created_at', 'Más recientes'),
      ],
    );

/// Directorio de músicos (acento azul: música), paginado y con búsqueda y filtros en el servidor. La lista vive
/// fuera de la pantalla: al volver de un perfil siguen la búsqueda, los filtros y lo cargado.
class MusiciansScreen extends ConsumerStatefulWidget {
  const MusiciansScreen({super.key});

  @override
  ConsumerState<MusiciansScreen> createState() => _MusiciansScreenState();
}

class _MusiciansScreenState extends ConsumerState<MusiciansScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = ref.read(musicianListProvider).search;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Busca al dejar de escribir (antes: 1 petición por letra).
  void _buscar(String v) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 450),
      () => ref.read(musicianListProvider.notifier).setSearch(v.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final state = ref.watch(musicianListProvider);
    final notifier = ref.read(musicianListProvider.notifier);
    final definicion = definicionFiltrosMusicos(
      ref.watch(musicGenresProvider).valueOrNull ?? const <MusicGenreModel>[],
      ref.watch(musicianFilterCitiesProvider).valueOrNull ?? const <String>[],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        // Navigator.pop también avisa aquí (didPop == true) aunque canPop sea
        // false: sin este chequeo se haría un segundo pop.
        if (didPop) return;
        context.canPop() ? context.pop() : context.go('/home');
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MÚSICA DE NARIÑO',
                style: AppTypography.caption(
                  color: nc.musica.ink,
                ).copyWith(letterSpacing: 0.8),
              ),
              const Text('Músicos'),
            ],
          ),
        ),
        body: Column(
          children: [
            const NcPestanasSeccion(
              pestanas: kPestanasArtistas,
              actual: '/musicians',
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await notifier.load();
                  // La lista nueva trae lo que dice el servidor: manda sobre los cambios de la sesión
                  ref.read(seguidosProvider.notifier).olvidar();
                },
                child: NotificationListener<ScrollNotification>(
                  // Cerca del final se pide la página siguiente; tras un fallo, solo con «Reintentar».
                  onNotification: (n) {
                    if (n.metrics.axis == Axis.vertical &&
                        n.metrics.extentAfter < 400 &&
                        !ref.read(musicianListProvider).hasError) {
                      notifier.loadMore();
                    }
                    return false;
                  },
                  child: ListView(
                    padding: const EdgeInsets.only(top: 14, bottom: 24),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: MusicosBuscador(
                          controller: _searchCtrl,
                          onChanged: _buscar,
                          onClear: () {
                            _searchCtrl.clear();
                            _buscar('');
                          },
                        ),
                      ),
                      const SizedBox(height: 4),
                      FiltrosDirectorioBarra(
                        definicion: definicion,
                        filtros: state.filtros,
                        accent: nc.musica,
                        onAbrir: () => FiltrosDirectorioSheet.abrir(
                          context,
                          definicion: definicion,
                          filtros: state.filtros,
                          accent: nc.musica,
                          onAplicar: notifier.setFiltros,
                        ),
                        onCambiar: notifier.setFiltros,
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: DescubrirBanner(
                          onTap: () => context.push('/music-discovery'),
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (state.isLoading && state.musicians.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (state.hasError && state.musicians.isEmpty)
                        NcEmptyState(
                          icon: Icons.cloud_off_rounded,
                          accent: nc.tomateA,
                          title: 'No pudimos cargar los músicos',
                          message: state.errorMessage!,
                          actionLabel: 'Reintentar',
                          onAction: notifier.load,
                        )
                      else if (state.musicians.isEmpty)
                        NcEmptyState(
                          icon: Icons.music_off_outlined,
                          accent: nc.musica,
                          title: 'No encontramos músicos',
                          message: state.filtros.activos > 0
                              ? 'Prueba con otros filtros o quítalos.'
                              : 'Prueba con otro nombre o género.',
                          actionLabel: 'Ver todos',
                          onAction: () {
                            _searchCtrl.clear();
                            notifier.clearFilters();
                          },
                        )
                      else ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                          child: Text(
                            state.total == 1
                                ? '1 músico'
                                : '${state.total} músicos',
                            style: AppTypography.labelMedium(
                              color: nc.textSecondary,
                            ),
                          ),
                        ),
                        for (final m in state.musicians)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: MusicoCard(musician: m),
                          ),
                        _pie(state, notifier),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Fin de la lista: indicador mientras carga la siguiente página o error con reintento.
  Widget _pie(MusicianListState state, MusicianListNotifier notifier) {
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
