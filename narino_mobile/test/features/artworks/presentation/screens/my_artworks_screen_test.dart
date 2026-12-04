import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/my_artworks_screen.dart';
import 'package:narino_cultura/features/profile/domain/profile_state.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';

import '../../../../support/filtros_obras.dart';
import '../../../../support/pantalla_movil.dart';
import '../../../../support/covb_app.dart';
import '../../../../support/covb_artwork_repo.dart';
import '../../../../support/covb_profile_notifier.dart';
import '../../../../support/test_helpers.dart';

ArtworkModel _obra(String id, String titulo, String estado, DateTime fecha,
        {double? precio}) =>
    ArtworkModel(
      id: id,
      titulo: titulo,
      descripcion: '',
      categoria: 'Pintura',
      precio: precio,
      estado: estado,
      imagenes: const [],
      artistaId: 'a',
      artistaNombre: 'Ana',
      viewsCount: 4,
      esFavorito: false,
      creadoEn: fecha,
    );

void main() {
  setUpAll(ensureApiClientInitialized);

  late CovbArtworkRepo repo;
  late CovbProfileNotifier perfil;
  late dynamic router;

  final obras = [
    _obra('1', 'Antigua', 'vendida', DateTime(2024), precio: 1000),
    _obra('2', 'Reciente', 'disponible', DateTime(2025, 6), precio: 2000),
    _obra('3', 'En puja', 'en_subasta', DateTime(2025, 3)),
  ];

  Future<void> abrir(
    WidgetTester tester, {
    List<ArtworkModel>? lista,
    Object? error,
    ProfileState estadoPerfil = const ProfileState(),
    bool perfilAlCargar = false,
    Object? deleteError,
    Future<void>? puerta,
  }) async {
    pantallaPequena(tester);
    repo = CovbArtworkRepo(obras: lista ?? obras)
      ..error = error
      ..deleteError = deleteError
      ..puerta = puerta;
    perfil = CovbProfileNotifier(
      inicial: estadoPerfil,
      alCargar: perfilAlCargar ? covbPerfil() : null,
    );
    router = covbRouterApilado(const MyArtworksScreen());
    await tester.pumpWidget(covbApp(
      const SizedBox(),
      router: router,
      overrides: [
        artworkRepositoryProvider.overrideWithValue(repo),
        myProfileProvider.overrideWith((_) => perfil),
      ],
    ));
    router.push('/pantalla');
    await tester.pumpAndSettle();
  }

  ProfileState conPerfil() => ProfileState(profile: covbPerfil());

  testWidgets('muestra el indicador mientras carga', (tester) async {
    repo = CovbArtworkRepo(obras: obras);
    await tester.pumpWidget(covbApp(
      const MyArtworksScreen(),
      overrides: [
        artworkRepositoryProvider.overrideWithValue(repo),
        myProfileProvider
            .overrideWith((_) => CovbProfileNotifier(inicial: conPerfil())),
      ],
    ));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('lista las obras de la más reciente a la más antigua',
      (tester) async {
    await abrir(tester, estadoPerfil: conPerfil());
    final y = [
      for (final t in ['Reciente', 'En puja', 'Antigua'])
        tester.getTopLeft(find.text(t)).dy
    ];
    // En una grilla de 2 columnas el orden se lee por fila y luego columna.
    expect(find.text('Reciente'), findsOneWidget);
    expect(find.text('En puja'), findsOneWidget);
    expect(find.text('Antigua'), findsOneWidget);
    expect(y[0] <= y[2], isTrue);
    expect(perfil.cargas, 0, reason: 'el perfil ya estaba cargado');
  });

  testWidgets('sin perfil en memoria lo carga antes de pedir las obras',
      (tester) async {
    await abrir(tester, perfilAlCargar: true);
    expect(perfil.cargas, 1);
    expect(find.text('Reciente'), findsOneWidget);
  });

  testWidgets('si no hay perfil de artista explica cómo seguir',
      (tester) async {
    await abrir(tester);
    expect(find.textContaining('No encontramos tu perfil de artista'),
        findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('si falla la carga ofrece reintentar y se recupera',
      (tester) async {
    await abrir(tester, estadoPerfil: conPerfil(), error: 'x');
    expect(find.text('No se pudieron cargar tus obras.'), findsOneWidget);
    repo.error = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Reciente'), findsOneWidget);
    expect(find.text('Algo salió mal'), findsNothing);
  });

  testWidgets('sin obras invita a publicar la primera', (tester) async {
    await abrir(tester, estadoPerfil: conPerfil(), lista: const []);
    expect(find.text('Tu galería está esperando'), findsOneWidget);
    await tester.tap(find.text('Publicar mi primera obra'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /artworks/publish'), findsOneWidget);
  });

  testWidgets('al volver de publicar recarga la lista', (tester) async {
    await abrir(tester, estadoPerfil: conPerfil());
    await tester.tap(find.byTooltip('Publicar obra'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /artworks/publish'), findsOneWidget);
    repo.obras = [..._obrasNuevas()];
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Recién publicada'), findsOneWidget);
  });

  group('filtros por estado', () {
    testWidgets('los contadores suman por estado', (tester) async {
      await abrir(tester, estadoPerfil: conPerfil());
      expect(find.bySemanticsLabel('Todas: 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Disponibles: 1'), findsOneWidget);
      expect(find.bySemanticsLabel('En subasta: 1'), findsOneWidget);
      await mostrarFiltro(tester, 'Vendidas');
      expect(find.bySemanticsLabel('Vendidas: 1'), findsOneWidget);
    });

    testWidgets('los contadores por estado suman el total, con Inactivas',
        (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [
            ...obras,
            _obra('4', 'En revisión', 'inactiva', DateTime(2026)),
          ]);
      expect(find.bySemanticsLabel('Todas: 4'), findsOneWidget);
      expect(find.bySemanticsLabel('Disponibles: 1'), findsOneWidget);
      expect(find.bySemanticsLabel('En subasta: 1'), findsOneWidget);
      await mostrarFiltro(tester, 'Vendidas');
      expect(find.bySemanticsLabel('Vendidas: 1'), findsOneWidget);
      await mostrarFiltro(tester, 'Inactivas');
      expect(find.bySemanticsLabel('Inactivas: 1'), findsOneWidget);
    });

    testWidgets('el filtro Inactivas deja solo las obras pendientes de revisión',
        (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [
            ...obras,
            _obra('4', 'En revisión', 'inactiva', DateTime(2026)),
          ]);
      await tester.tap(await mostrarFiltro(tester, 'Inactivas'));
      await tester.pumpAndSettle();
      expect(find.text('En revisión'), findsOneWidget);
      expect(find.text('Reciente'), findsNothing);
      expect(find.text('Inactiva'), findsWidgets);
    });

    testWidgets('elegir un estado deja solo esas obras y Todas las devuelve',
        (tester) async {
      await abrir(tester, estadoPerfil: conPerfil());
      await tester.tap(await mostrarFiltro(tester, 'Vendidas'));
      await tester.pumpAndSettle();
      expect(find.text('Antigua'), findsOneWidget);
      expect(find.text('Reciente'), findsNothing);
      await tester.tap(await mostrarFiltro(tester, 'Todas'));
      await tester.pumpAndSettle();
      expect(find.text('Reciente'), findsOneWidget);
    });

    testWidgets('un estado sin obras lo dice', (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [_obra('2', 'Reciente', 'disponible', DateTime(2025))]);
      await tester.tap(await mostrarFiltro(tester, 'Vendidas'));
      await tester.pumpAndSettle();
      expect(find.text('No tienes obras en este estado.'), findsOneWidget);
    });
  });

  group('acciones de la tarjeta', () {
    testWidgets('tocar la tarjeta abre la obra', (tester) async {
      await abrir(tester, estadoPerfil: conPerfil());
      await tester.tap(find.text('Reciente'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /artworks/2'), findsOneWidget);
    });

    testWidgets('Editar abre la edición y recarga al volver', (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [_obra('2', 'Reciente', 'disponible', DateTime(2025))]);
      await tester.tap(find.byTooltip('Opciones de la obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /artworks/2/edit'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Reciente'), findsOneWidget);
    });

    testWidgets('Subastar abre la creación de subasta', (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [_obra('2', 'Reciente', 'disponible', DateTime(2025))]);
      await tester.tap(find.byTooltip('Opciones de la obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Subastar'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /auctions/new'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Reciente'), findsOneWidget);
    });

    testWidgets('una obra inactiva (en revisión) permite editar y eliminar, '
        'pero no subastar', (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [_obra('4', 'En revisión', 'inactiva', DateTime(2026))]);
      await tester.tap(find.byTooltip('Opciones de la obra'));
      await tester.pumpAndSettle();
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Eliminar'), findsOneWidget);
      expect(find.text('Subastar'), findsNothing);

      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();
      expect(repo.borradas, ['4']);
    });

    testWidgets('una obra en subasta solo permite editar', (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [_obra('3', 'En puja', 'en_subasta', DateTime(2025))]);
      await tester.tap(find.byTooltip('Opciones de la obra'));
      await tester.pumpAndSettle();
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Subastar'), findsNothing);
      expect(find.text('Eliminar'), findsNothing);
    });

    testWidgets('una obra vendida solo permite editar', (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [_obra('1', 'Antigua', 'vendida', DateTime(2024))]);
      await tester.tap(find.byTooltip('Opciones de la obra'));
      await tester.pumpAndSettle();
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Subastar'), findsNothing);
      expect(find.text('Eliminar'), findsNothing);
    });

    testWidgets('Eliminar con confirmación borra la obra y avisa',
        (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [_obra('2', 'Reciente', 'disponible', DateTime(2025))]);
      await tester.tap(find.byTooltip('Opciones de la obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(
          find.textContaining('"Reciente" dejará de aparecer'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();
      expect(repo.borradas, ['2']);
      expect(find.text('Obra eliminada'), findsOneWidget);
      expect(find.text('Tu galería está esperando'), findsOneWidget);
      expect(perfil.cargas, 1, reason: 'refresca los contadores del perfil');
    });

    for (final falla in [false, true]) {
      testWidgets(
          'si se sale mientras se borra${falla ? ' y falla' : ''}, no pasa nada',
          (tester) async {
        final gate = Completer<void>();
        await abrir(tester,
            estadoPerfil: conPerfil(),
            lista: [_obra('2', 'Reciente', 'disponible', DateTime(2025))],
            deleteError: falla ? 'x' : null,
            puerta: gate.future);
        await tester.tap(find.byTooltip('Opciones de la obra'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Eliminar'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
        await tester.pump();

        router.pop();
        await tester.pumpAndSettle();
        gate.complete();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('cancelar la confirmación no borra', (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [_obra('2', 'Reciente', 'disponible', DateTime(2025))]);
      await tester.tap(find.byTooltip('Opciones de la obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(repo.borradas, isEmpty);
      expect(find.text('Reciente'), findsOneWidget);
    });

    testWidgets('si el servidor rechaza el borrado lo avisa y conserva la obra',
        (tester) async {
      await abrir(tester,
          estadoPerfil: conPerfil(),
          lista: [_obra('2', 'Reciente', 'disponible', DateTime(2025))],
          deleteError: 'x');
      await tester.tap(find.byTooltip('Opciones de la obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();
      expect(find.text('No se pudo eliminar la obra.'), findsOneWidget);
      expect(find.text('Reciente'), findsOneWidget);
    });
  });
}

List<ArtworkModel> _obrasNuevas() =>
    [_obra('9', 'Recién publicada', 'disponible', DateTime(2026))];
