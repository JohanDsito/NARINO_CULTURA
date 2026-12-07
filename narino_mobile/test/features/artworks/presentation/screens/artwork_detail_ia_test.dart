import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/data/artwork_repository.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/mejora_ia_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/artwork_detail_body.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/features/profile/domain/profile_state.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';

import '../../../../support/covb_api.dart';
import '../../../../support/covb_app.dart';
import '../../../../support/covb_artwork_notifier.dart';
import '../../../../support/covb_cart_notifier.dart';
import '../../../../support/covb_fake_adapter.dart';
import '../../../../support/covb_favorites_notifier.dart';
import '../../../../support/covb_profile_notifier.dart';
import '../../../../support/pantalla_movil.dart';

ArtworkModel _obra({
  String slug = 'ana-diaz',
  String estado = 'disponible',
  String descripcion = 'Descripción original.',
  String aiDescripcion = '',
}) =>
    ArtworkModel(
      id: '7',
      titulo: 'Máscara del Carnaval',
      descripcion: descripcion,
      categoria: 'Pintura',
      precio: 3000,
      estado: estado,
      imagenes: const [],
      artistaId: 'a',
      artistaSlug: slug,
      artistaNombre: 'Ana Díaz',
      viewsCount: 3,
      esFavorito: false,
      creadoEn: DateTime(2025),
      aiDescription: aiDescripcion,
    );

const _boton = 'Mejorar descripción con IA';
const _avisoSugerida = 'Te sugerimos una descripción: revísala antes de usarla.';

void main() {
  late CovbRespuesta Function(RequestOptions) handler;
  late CovbFakeAdapter api;

  setUp(() {
    handler = (_) => (
          status: 200,
          data: {
            'ai_tags': ['máscara'],
            'ai_description': 'Una máscara festiva escrita por la IA.',
            'model_used': 'gemini',
          }
        );
    api = covbInstalarApi((o) => handler(o));
  });

  List<Override> overrides(String? rol, List<Override> extra) => [
        favoritesProvider.overrideWith((_) => CovbFavoritesNotifier()),
        artworkProvider
            .overrideWith((_) => CovbArtworkNotifier(const ArtworkState())),
        profileProvider.overrideWith((_) => CovbProfileNotifier(
              inicial: const ProfileState(),
              alCargar: covbPerfil(id: 'ana-diaz'),
            )),
        cartProvider.overrideWith((_) => CovbCartNotifier()),
        currentUserRoleProvider.overrideWith((ref) async => rol),
        ...extra,
      ];

  Future<void> abrir(
    WidgetTester tester, {
    ArtworkModel? obra,
    String? rol = 'artista',
    List<Override> extra = const [],
  }) async {
    pantallaMovil(tester);
    final router = covbRouterApilado(
      Scaffold(body: ArtworkDetailBody(artwork: obra ?? _obra())),
    );
    await tester.pumpWidget(covbApp(const SizedBox(),
        router: router, overrides: overrides(rol, extra)));
    router.push('/pantalla');
    await tester.pumpAndSettle();
  }

  /// Toca un botón de la hoja: la barra de compra fija de abajo lo tapa si
  /// queda al borde, así que se sube un poco más después de hacerlo visible.
  Future<void> tocar(WidgetTester tester, String texto) async {
    await tester.ensureVisible(find.text(texto));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.tap(find.text(texto));
    await tester.pumpAndSettle();
  }

  Future<void> tocarBoton(WidgetTester tester) async {
    await tester.ensureVisible(find.text(_boton));
    await tester.tap(find.text(_boton));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'el dueño pide la mejora: la sugerida aparece aparte y su descripción '
      'sigue igual (#S2)', (tester) async {
    await abrir(tester);
    expect(find.text('Descripción original.'), findsOneWidget);

    await tocarBoton(tester);

    final post = api.pedidas.firstWhere((p) => p.method == 'POST');
    expect(post.path, '/api/v1/artworks/7/ai-enhance/');
    expect(post.data, {'regenerate_description': false});
    expect(find.text('Una máscara festiva escrita por la IA.'), findsOneWidget);
    expect(find.text('Sugerida con IA · solo tú la ves'), findsOneWidget);
    expect(find.text('Descripción original.'), findsOneWidget);
    expect(find.text(_avisoSugerida), findsOneWidget);
  });

  testWidgets('si la IA devuelve la misma descripción, lo dice y no sugiere',
      (tester) async {
    handler = (_) => (
          status: 200,
          data: {'ai_tags': [], 'ai_description': 'Descripción original.'}
        );
    await abrir(tester);
    await tocarBoton(tester);
    expect(find.text('La IA no encontró una descripción distinta a la tuya.'),
        findsOneWidget);
    expect(find.text('Sugerida con IA · solo tú la ves'), findsNothing);
  });

  testWidgets('el dueño ve la sugerida aparte de su descripción',
      (tester) async {
    await abrir(tester, obra: _obra(aiDescripcion: 'Ya mejorada.'));
    expect(find.text('Ya mejorada.'), findsOneWidget);
    expect(find.text('Descripción original.'), findsOneWidget);
  });

  testWidgets('quien no es el dueño no ve la sugerida', (tester) async {
    await abrir(tester,
        obra: _obra(slug: 'otra-artista', aiDescripcion: 'Ya mejorada.'));
    expect(find.text('Ya mejorada.'), findsNothing);
    expect(find.text('Descripción original.'), findsOneWidget);
  });

  for (final (usar, boton, aviso, descripcion) in [
    (
      true,
      'Usar esta descripción',
      'Ahora es la descripción de tu obra.',
      'Ya mejorada.'
    ),
    (
      false,
      'Descartar',
      'Descartamos la sugerencia.',
      'Descripción original.'
    ),
  ]) {
    testWidgets('el dueño toca «$boton»', (tester) async {
      handler = (o) => (
            status: 200,
            data: {
              'id': '7',
              'title': 'Máscara del Carnaval',
              'description': descripcion,
              'ai_description': '',
              'status': 'DISPONIBLE',
              'artist_slug': 'ana-diaz',
            }
          );
      await abrir(tester, obra: _obra(aiDescripcion: 'Ya mejorada.'));
      await tocar(tester, boton);

      final post = api.pedidas.lastWhere((p) => p.method == 'POST');
      expect(post.path, '/api/v1/artworks/7/ai-suggestion/');
      expect(post.data, {'accept': usar});
      expect(find.text(aviso), findsOneWidget);
      expect(find.text('Sugerida con IA · solo tú la ves'), findsNothing);
      expect(find.text(descripcion), findsOneWidget);
    });
  }

  testWidgets('si guardar la decisión falla, lo dice y la sugerida sigue',
      (tester) async {
    handler = (_) => (
          status: 400,
          data: {'detail': 'Esta obra no tiene una descripción sugerida.'}
        );
    await abrir(tester, obra: _obra(aiDescripcion: 'Ya mejorada.'));
    await tocar(tester, 'Descartar');
    expect(find.text('Esta obra no tiene una descripción sugerida.'),
        findsOneWidget);
    expect(find.text('Ya mejorada.'), findsOneWidget);
  });

  testWidgets('quien no es el dueño no ve el botón', (tester) async {
    await abrir(tester, obra: _obra(slug: 'otra-artista'));
    expect(find.text(_boton), findsNothing);
  });

  testWidgets('un comprador no ve el botón', (tester) async {
    await abrir(tester, rol: 'comprador');
    expect(find.text(_boton), findsNothing);
  });

  testWidgets('un administrador que no es el dueño no ve el botón',
      (tester) async {
    await abrir(tester, rol: 'admin');
    expect(find.text(_boton), findsNothing);
  });

  testWidgets('una obra que no está disponible no muestra el botón',
      (tester) async {
    await abrir(tester, obra: _obra(estado: 'vendida'));
    expect(find.text(_boton), findsNothing);
  });

  testWidgets('si la IA falla (400) avisa que no está disponible',
      (tester) async {
    handler = (_) => (status: 400, data: {'detail': 'sin IA'});
    await abrir(tester);

    await tocarBoton(tester);

    expect(find.text('El servicio de IA no está disponible.'), findsOneWidget);
    expect(find.text('Descripción original.'), findsOneWidget);
  });

  testWidgets('si se usó muchas veces seguidas (429) lo dice', (tester) async {
    handler = (_) => (status: 429, data: {'detail': 'throttled'});
    await abrir(tester);

    await tocarBoton(tester);

    expect(
        find.text('Usaste la IA muchas veces seguidas. Intenta en un minuto.'),
        findsOneWidget);
  });

  testWidgets('mientras la IA trabaja el botón está deshabilitado',
      (tester) async {
    final respuesta = Completer<ArtworkModel>();
    await abrir(tester, extra: [
      artworkRepositoryProvider.overrideWithValue(_RepoLento(respuesta.future)),
    ]);

    await tester.ensureVisible(find.text(_boton));
    await tester.tap(find.text(_boton));
    await tester.pump();

    expect(find.text('Mejorando con IA…'), findsOneWidget);
    expect(find.text(_boton), findsNothing);
    final boton = tester.widget<OutlinedButton>(find.ancestor(
        of: find.text('Mejorando con IA…'),
        matching: find.byType(OutlinedButton)));
    expect(boton.onPressed, isNull);

    respuesta.complete(_obra(aiDescripcion: 'Lista.'));
    await tester.pumpAndSettle();
    expect(find.text('Lista.'), findsOneWidget);
    expect(find.text(_boton), findsOneWidget);
  });

  testWidgets('si la pantalla recibe otra obra, muestra la nueva',
      (tester) async {
    final obra = ValueNotifier(_obra());
    pantallaMovil(tester);
    final router = covbRouterApilado(Scaffold(
      body: ValueListenableBuilder<ArtworkModel>(
        valueListenable: obra,
        builder: (_, o, __) => ArtworkDetailBody(artwork: o),
      ),
    ));
    await tester.pumpWidget(covbApp(const SizedBox(),
        router: router, overrides: overrides('artista', const [])));
    router.push('/pantalla');
    await tester.pumpAndSettle();
    expect(find.text('Descripción original.'), findsOneWidget);

    obra.value = _obra(descripcion: 'Otra descripción.');
    await tester.pumpAndSettle();

    expect(find.text('Otra descripción.'), findsOneWidget);
    expect(find.text('Descripción original.'), findsNothing);
  });

  testWidgets('si se sale de la pantalla mientras la IA trabaja no pasa nada',
      (tester) async {
    final respuesta = Completer<ArtworkModel>();
    await abrir(tester, extra: [
      artworkRepositoryProvider.overrideWithValue(_RepoLento(respuesta.future)),
    ]);
    await tester.ensureVisible(find.text(_boton));
    await tester.tap(find.text(_boton));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    respuesta.complete(_obra(aiDescripcion: 'Tarde.'));
    await tester.pumpAndSettle();

    expect(find.text(_avisoSugerida), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dos toques en el mismo cuadro piden la mejora una sola vez',
      (tester) async {
    await abrir(tester);
    await tester.ensureVisible(find.text(_boton));

    await tester.tap(find.text(_boton));
    await tester.tap(find.text(_boton), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(api.pedidas.where((p) => p.method == 'POST'), hasLength(1));
    expect(find.text(_avisoSugerida), findsOneWidget);
  });

  test('pedir la mejora dos veces a la vez solo llama una vez', () async {
    final respuesta = Completer<ArtworkModel>();
    final container = ProviderContainer(overrides: [
      artworkRepositoryProvider.overrideWithValue(_RepoLento(respuesta.future)),
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(mejoraIaProvider('7'), (_, __) {});
    addTearDown(sub.close);
    final notifier = container.read(mejoraIaProvider('7').notifier);

    final primera = notifier.mejorar(_obra());
    final segunda = await notifier.mejorar(_obra());
    respuesta.complete(_obra(aiDescripcion: 'Lista.'));
    final r = await primera;

    expect(segunda, isNull);
    expect(r!.obra!.aiDescription, 'Lista.');
    expect(container.read(mejoraIaProvider('7')), isFalse);
  });

  test('si la IA falla, devuelve el mensaje y deja de cargar', () async {
    final container = ProviderContainer(overrides: [
      artworkRepositoryProvider.overrideWithValue(_RepoFalla()),
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(mejoraIaProvider('7'), (_, __) {});
    addTearDown(sub.close);

    final r =
        await container.read(mejoraIaProvider('7').notifier).mejorar(_obra());

    expect(r!.obra, isNull);
    expect(r.error, 'El servicio de IA no está disponible.');
    expect(container.read(mejoraIaProvider('7')), isFalse);
  });

  test(
      'decidir la sugerida dos veces a la vez solo llama una vez; si falla '
      'devuelve el mensaje', () async {
    final respuesta = Completer<ArtworkModel>();
    final container = ProviderContainer(overrides: [
      artworkRepositoryProvider.overrideWithValue(_RepoLento(respuesta.future)),
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(mejoraIaProvider('7'), (_, __) {});
    addTearDown(sub.close);
    final notifier = container.read(mejoraIaProvider('7').notifier);

    final primera = notifier.decidir(_obra(), usar: true);
    expect(await notifier.decidir(_obra(), usar: false), isNull);
    respuesta.complete(_obra(descripcion: 'Usada.'));
    expect((await primera)!.obra!.descripcion, 'Usada.');
    expect(container.read(mejoraIaProvider('7')), isFalse);

    final falla = ProviderContainer(overrides: [
      artworkRepositoryProvider.overrideWithValue(_RepoFalla()),
    ]);
    addTearDown(falla.dispose);
    final sub2 = falla.listen(mejoraIaProvider('7'), (_, __) {});
    addTearDown(sub2.close);
    final r = await falla
        .read(mejoraIaProvider('7').notifier)
        .decidir(_obra(), usar: false);
    expect((r!.obra, r.error), (null, 'No se pudo guardar.'));
    expect(falla.read(mejoraIaProvider('7')), isFalse);
  });
}

class _RepoLento extends ArtworkRepository {
  _RepoLento(this._respuesta);
  final Future<ArtworkModel> _respuesta;

  @override
  Future<ArtworkModel> mejorarConIa(ArtworkModel obra) => _respuesta;

  @override
  Future<ArtworkModel> decidirSugerencia(ArtworkModel obra,
          {required bool usar}) =>
      _respuesta;
}

class _RepoFalla extends ArtworkRepository {
  @override
  Future<ArtworkModel> mejorarConIa(ArtworkModel obra) async =>
      throw 'El servicio de IA no está disponible.';

  @override
  Future<ArtworkModel> decidirSugerencia(ArtworkModel obra,
          {required bool usar}) async =>
      throw 'No se pudo guardar.';
}
