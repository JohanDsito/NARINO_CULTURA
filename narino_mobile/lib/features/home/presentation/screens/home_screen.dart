import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/categorias_recientes.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../artworks/data/artwork_repository.dart';
import '../../../artworks/domain/artwork_model.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../events/data/events_repository.dart';
import '../../../events/domain/event_model.dart';
import '../../data/recomendaciones_service.dart';
import '../../domain/recomendaciones.dart';
import 'home_screen/agenda_section.dart';
import 'home_screen/disciplines_carousel.dart';
import 'home_screen/featured_strip.dart';
import 'home_screen/hero_section.dart';
import 'home_screen/home_connection_banner.dart';
import 'home_screen/home_header_actions.dart';
import 'home_screen/recommended_strip.dart';
import 'home_screen/recommended_music_strip.dart';
import '../../../../core/providers/guardar_un_rato.dart';

// ─── Providers ────────────────────────────────────────────────────────────────

final homeFeaturedArtworksProvider =
    FutureProvider.autoDispose.family<List<ArtworkModel>, int>(
  (ref, limit) async {
    ref.guardarPor(kGuardarListas);
    final result =
        await ArtworkRepository().getCatalog(ordenarPor: 'relevancia');
    return result.artworks.take(limit).toList();
  },
);

/// Próximos eventos ordenados por fecha (la agenda usa hasta [limit]).
final homeUpcomingEventsProvider =
    FutureProvider.autoDispose.family<List<EventModel>, int>(
  (ref, limit) async {
    ref.guardarPor(kGuardarListas);
    final list = await EventsRepository().getEvents(mostrarPasados: false);
    final upcoming = list.where((e) => !e.esPasado).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    return upcoming.take(limit).toList();
  },
);

/// RF31: recomendaciones de obras y eventos. Se vuelven a pedir al entrar o
/// salir de la sesión; las categorías recientes salen del teléfono.
final homeRecommendationsProvider =
    FutureProvider.autoDispose<Recomendaciones>((ref) async {
  ref.guardarPor(kGuardarListas);
  ref.watch(authProvider.select((s) => s.status));
  final categorias = await const CategoriasRecientes().leer();
  return RecomendacionesService().obtener(categorias);
});

// ─── Pantalla principal ───────────────────────────────────────────────────────

/// Inicio (`narino_cultura_movil_2_inicio.html`): hero, disciplinas en
/// carrusel, obras destacadas y agenda con calendario, sobre el fondo carnaval
/// que pinta el shell.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Al volver a la pestaña se ve lo guardado al instante y se actualiza en segundo plano, sin la carga de nuevo
    if (ref.exists(homeFeaturedArtworksProvider(kHomeFeaturedLimit))) {
      // El contenedor sigue vivo aunque la pantalla se cierre antes del siguiente cuadro
      final contenedor = ProviderScope.containerOf(context, listen: false);
      WidgetsBinding.instance.addPostFrameCallback((_) => contenedor
        ..invalidate(homeFeaturedArtworksProvider)
        ..invalidate(homeUpcomingEventsProvider)
        ..invalidate(homeRecommendationsProvider));
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(homeFeaturedArtworksProvider);
    ref.invalidate(homeUpcomingEventsProvider);
    ref.invalidate(homeRecommendationsProvider);
    await Future.wait([
      ref.read(homeFeaturedArtworksProvider(kHomeFeaturedLimit).future),
      ref.read(homeUpcomingEventsProvider(kHomeAgendaLimit).future),
    ].map((f) => f.catchError((_) => const <Never>[])));
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    const headerHeight = NcGlassHeader.contentHeight;

    return Scaffold(
      // Transparente: el fondo carnaval lo pinta el shell.
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: const NcGlassHeader(actions: homeHeaderActions),
      body: RefreshIndicator(
        edgeOffset: topInset + headerHeight,
        onRefresh: _refresh,
        child: ListView(
          padding: EdgeInsets.only(top: topInset + headerHeight + 28, bottom: 32),
          children: [
            HomeConnectionBanner(onRetry: _refresh),
            const HeroSection(),
            const SizedBox(height: 44),
            const DisciplinesCarousel(),
            const SizedBox(height: 44),
            const RecommendedStrip(),
            const RecommendedMusicStrip(),
            const FeaturedStrip(),
            const AgendaSection(),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'home-chatbot',
        tooltip: 'Asistente IA',
        onPressed: () => context.push('/chatbot'),
        child: const Icon(Icons.auto_awesome_outlined),
      ),
    );
  }
}
