import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';
import 'package:narino_cultura/features/music_discovery/data/music_discovery_repository.dart';
import 'package:narino_cultura/features/music_discovery/presentation/providers/music_discovery_provider.dart';
import 'package:narino_cultura/features/music_discovery/presentation/screens/music_discovery_screen.dart';
import 'package:narino_cultura/features/musicians/data/musician_repository.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/features/pilot/presentation/providers/pilot_provider.dart';

import '../../../support/pilot_falso.dart';
import '../../../support/profile_pump.dart';

class _MockDiscovery extends Mock implements MusicDiscoveryRepository {}

class _MockMusicians extends Mock implements MusicianRepository {}

MusicianModel _m(String slug) => MusicianModel.fromJson({
      'slug': slug,
      'artistic_name': 'Músico $slug',
      'genres': ['Andina'],
    });

void main() {
  late _MockDiscovery repo;

  setUp(() {
    repo = _MockDiscovery();
  });

  Future<GoRouter> pump(WidgetTester tester, {List<Override> extra = const []}) async {
    final musicians = _MockMusicians();
    when(() => musicians.getFollowingSlugs()).thenAnswer((_) async => <String>{});
    final router = await pumpProfileRouted(
      tester,
      const MusicDiscoveryScreen(),
      overrides: [
        musicDiscoveryRepositoryProvider.overrideWithValue(repo),
        musicianRepositoryProvider.overrideWithValue(musicians),
        ...extra,
      ],
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('estado inicial: sugerencias y botón desactivado', (tester) async {
    await pump(tester);

    expect(find.text('Descubre tu sonido'), findsOneWidget);
    expect(find.text('Prueba con'), findsOneWidget);
    expect(find.text('Música andina de Nariño'), findsOneWidget);
    expect(find.byTooltip('Borrar'), findsNothing);
    expect(tester.widget<NcPrimaryButton>(find.byType(NcPrimaryButton)).onPressed,
        isNull);
  });

  testWidgets('tocar una sugerencia busca con su texto', (tester) async {
    when(() => repo.getRecommendations(any()))
        .thenAnswer((_) async => [_m('a')]);
    await pump(tester);

    await tester.tap(find.text('Cumbia nariñense'));
    await tester.pumpAndSettle();

    verify(() => repo.getRecommendations('Cumbia nariñense')).called(1);
    expect(find.text('Para "Cumbia nariñense"'), findsOneWidget);
    expect(find.text('Músico a'), findsOneWidget);
    expect(find.text('Prueba con'), findsNothing);
  });

  testWidgets('escribir y pulsar "Recomiéndame" busca lo escrito',
      (tester) async {
    when(() => repo.getRecommendations(any()))
        .thenAnswer((_) async => [_m('a'), _m('b')]);
    await pump(tester);

    await tester.enterText(find.byType(TextField), '  algo tranquilo ');
    await tester.pump();
    await tester.tap(find.text('Recomiéndame'));
    await tester.pumpAndSettle();

    verify(() => repo.getRecommendations('algo tranquilo')).called(1);
    expect(find.text('Músico a'), findsOneWidget);
    expect(find.text('Músico b'), findsOneWidget);
  });

  testWidgets('enviar desde el teclado también busca', (tester) async {
    when(() => repo.getRecommendations(any()))
        .thenAnswer((_) async => [_m('a')]);
    await pump(tester);

    await tester.enterText(find.byType(TextField), 'jazz');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    verify(() => repo.getRecommendations('jazz')).called(1);
  });

  testWidgets('con el campo vacío el botón no busca', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Recomiéndame'), warnIfMissed: false);
    await tester.pump();

    verifyNever(() => repo.getRecommendations(any()));
  });

  testWidgets('muestra el indicador de carga mientras busca', (tester) async {
    when(() => repo.getRecommendations(any())).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return [_m('a')];
    });
    await pump(tester);

    await tester.tap(find.text('Chirimía del Pacífico'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(CircularProgressIndicator), findsWidgets);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Músico a'), findsOneWidget);
  });

  testWidgets('una segunda búsqueda reemplaza los resultados por el indicador',
      (tester) async {
    var llamadas = 0;
    when(() => repo.getRecommendations(any())).thenAnswer((_) async {
      llamadas++;
      if (llamadas == 2) {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      return [_m('a$llamadas')];
    });
    await pump(tester);
    await tester.tap(find.text('Trova pastusa'));
    await tester.pumpAndSettle();
    expect(find.text('Músico a1'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'otra cosa');
    await tester.pump();
    await tester.tap(find.text('Recomiéndame'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Músico a1'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Músico a2'), findsOneWidget);
  });

  testWidgets('sin resultados muestra "Sin coincidencias"', (tester) async {
    when(() => repo.getRecommendations(any())).thenAnswer((_) async => []);
    await pump(tester);

    await tester.tap(find.text('Trova pastusa'));
    await tester.pumpAndSettle();

    expect(find.text('Sin coincidencias'), findsOneWidget);
  });

  testWidgets('con error muestra el mensaje y "Reintentar" repite la consulta',
      (tester) async {
    var llamadas = 0;
    when(() => repo.getRecommendations(any())).thenAnswer((_) async {
      llamadas++;
      if (llamadas == 1) throw 'Sin conexión';
      return [_m('a')];
    });
    await pump(tester);

    await tester.tap(find.text('Trova pastusa'));
    await tester.pumpAndSettle();

    expect(find.text('No pudimos recomendarte ahora'), findsOneWidget);
    expect(find.text('Sin conexión'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    verify(() => repo.getRecommendations('Trova pastusa')).called(2);
    expect(find.text('Músico a'), findsOneWidget);
  });

  testWidgets('el botón "Borrar" limpia el campo y vuelve a las sugerencias',
      (tester) async {
    when(() => repo.getRecommendations(any()))
        .thenAnswer((_) async => [_m('a')]);
    await pump(tester);
    await tester.tap(find.text('Trova pastusa'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Borrar'));
    await tester.pumpAndSettle();

    expect(find.text('Prueba con'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '');
    expect(find.byTooltip('Borrar'), findsNothing);
  });

  testWidgets('tocar un resultado abre el perfil del músico', (tester) async {
    when(() => repo.getRecommendations(any()))
        .thenAnswer((_) async => [_m('juan')]);
    await pump(tester);
    await tester.tap(find.text('Trova pastusa'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Músico juan'));
    await tester.pumpAndSettle();

    expect(find.text('RUTA /musicians/juan'), findsOneWidget);
  });

  testWidgets('atrás sin historial vuelve a /musicians', (tester) async {
    await pump(tester);

    await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await tester.pumpAndSettle();

    expect(find.text('RUTA /musicians'), findsOneWidget);
  });

  testWidgets('atrás con historial hace pop a la pantalla anterior',
      (tester) async {
    final router = await pumpProfileRouted(
      tester,
      const Scaffold(body: Text('INICIO')),
      extraRoutes: [
        GoRoute(path: '/d', builder: (_, __) => const MusicDiscoveryScreen()),
      ],
      overrides: [
        musicDiscoveryRepositoryProvider.overrideWithValue(repo),
      ],
    );
    router.push('/d');
    await tester.pumpAndSettle();
    expect(find.text('Descubre tu sonido'), findsOneWidget);

    await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await tester.pumpAndSettle();

    expect(find.text('INICIO'), findsOneWidget);
    expect(find.text('Descubre tu sonido'), findsNothing);
  });

  // Prueba piloto guiada: la T4 se cumple al buscar músicos en lenguaje natural, cosa que el backend no ve
  testWidgets('en la prueba piloto, una búsqueda con resultados marca la de la T4', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'piloto_codigo': 'ABC234'});
    final piloto = PilotServiceFalso(sesionPilotoJson(actual: 'T4', estados: {'T1': 'terminada', 'T4': 'en_curso'}));
    when(() => repo.getRecommendations(any())).thenAnswer((_) async => [_m('a')]);
    await pump(tester, extra: [pilotServiceProvider.overrideWithValue(piloto)]);
    // En la app la franja ya lo tiene cargado desde el arranque
    ProviderScope.containerOf(tester.element(find.byType(MusicDiscoveryScreen))).read(pilotControllerProvider);
    await tester.pump();
    await tester.pump();
    expect(piloto.llamadas, ['ver ABC234']);

    await tester.tap(find.text('Cumbia nariñense'));
    await tester.pump();
    await tester.pump();
    expect(piloto.llamadas, ['ver ABC234', 'search ABC234']);

    // Al borrar, los resultados se van y no se vuelve a marcar
    await tester.tap(find.byTooltip('Borrar'));
    await tester.pump();
    await tester.pump();
    expect(piloto.llamadas, ['ver ABC234', 'search ABC234']);
  });
}
