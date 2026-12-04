import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/artwork_detail_body.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/page_dots.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/zoom_gallery.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/features/profile/domain/profile_state.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/covb_artwork_notifier.dart';
import '../../../../support/covb_cart_notifier.dart';
import '../../../../support/covb_favorites_notifier.dart';
import '../../../../support/covb_profile_notifier.dart';
import '../../../../support/test_helpers.dart' show ensureApiClientInitialized;

ArtworkModel _obra({
  List<String> imagenes = const [],
  String slug = 'ana-diaz',
  String descripcion = 'Una máscara de barniz.',
  double? precio = 3000,
}) =>
    ArtworkModel(
      id: '7',
      titulo: 'Máscara del Carnaval',
      descripcion: descripcion,
      categoria: 'Pintura',
      precio: precio,
      estado: 'disponible',
      imagenes: imagenes,
      artistaId: 'a',
      artistaSlug: slug,
      artistaNombre: 'Ana Díaz',
      viewsCount: 3,
      esFavorito: false,
      creadoEn: DateTime(2025),
    );

void main() {
  // Los repositorios por defecto de los notifiers leen `ApiClient.instance`.
  setUpAll(ensureApiClientInitialized);

  late CovbFavoritesNotifier favs;
  late CovbArtworkNotifier artworks;
  late CovbProfileNotifier perfil;

  Future<void> abrir(
    WidgetTester tester, {
    ArtworkModel? obra,
    String? rol,
    ProfileState estadoPerfil = const ProfileState(),
    bool perfilAlCargar = false,
    bool borrarOk = true,
  }) async {
    favs = CovbFavoritesNotifier();
    artworks = CovbArtworkNotifier(const ArtworkState())..borrarOk = borrarOk;
    perfil = CovbProfileNotifier(
      inicial: estadoPerfil,
      alCargar: perfilAlCargar ? covbPerfil(id: 'ana-diaz') : null,
    );
    final router = covbRouterApilado(
      Scaffold(body: ArtworkDetailBody(artwork: obra ?? _obra())),
    );
    await tester.pumpWidget(covbApp(
      const SizedBox(),
      router: router,
      overrides: [
        favoritesProvider.overrideWith((_) => favs),
        artworkProvider.overrideWith((_) => artworks),
        profileProvider.overrideWith((_) => perfil),
        cartProvider.overrideWith((_) => CovbCartNotifier()),
        currentUserRoleProvider.overrideWith((ref) async => rol),
      ],
    ));
    router.push('/pantalla');
    // Con imágenes de red el indicador de carga anima sin parar.
    if ((obra ?? _obra()).imagenes.isEmpty) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  testWidgets('muestra encabezado, artista, descripción y ficha técnica',
      (tester) async {
    await abrir(tester);
    expect(find.text('Máscara del Carnaval'), findsOneWidget);
    expect(find.text('Ana Díaz'), findsOneWidget);
    expect(find.text('Sobre la obra'), findsOneWidget);
    expect(find.text('Una máscara de barniz.'), findsOneWidget);
    expect(find.text('Ficha técnica'), findsOneWidget);
  });

  testWidgets('sin descripción omite el bloque "Sobre la obra"',
      (tester) async {
    await abrir(tester, obra: _obra(descripcion: ''));
    expect(find.text('Sobre la obra'), findsNothing);
  });

  testWidgets('carga los favoritos si aún no se habían cargado',
      (tester) async {
    await abrir(tester);
    expect(favs.cargas, 1);
  });

  testWidgets('el corazón alterna el favorito de la obra', (tester) async {
    await abrir(tester);
    expect(find.byTooltip('Agregar a favoritos'), findsOneWidget);
    await tester.tap(find.byTooltip('Agregar a favoritos'));
    await tester.pumpAndSettle();
    expect(favs.alternados, ['7']);
    expect(find.byTooltip('Quitar de favoritos'), findsOneWidget);
  });

  testWidgets('Volver regresa a la pantalla anterior', (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();
    expect(find.text('inicio'), findsOneWidget);
  });

  testWidgets('Compartir abre la hoja de compartir', (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Compartir'));
    await tester.pumpAndSettle();
    expect(find.text('Compartir obra'), findsOneWidget);
  });

  testWidgets('tocar la imagen abre el zoom y cerrar vuelve al detalle',
      (tester) async {
    await abrir(tester,
        obra: _obra(imagenes: const [
          'http://localhost/a.png',
          'http://localhost/b.png'
        ]));
    await tester.tap(find.text('Ver'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ZoomGallery), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    // Pasar de página avisa al detalle (punto activo).
    await tester.drag(find.byType(PageView).last, const Offset(-600, 0));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('2 / 2'), findsOneWidget);
  });

  testWidgets('sin imágenes el zoom no se abre', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Ver'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ZoomGallery), findsNothing);
  });

  testWidgets('los puntos de página cambian la imagen activa', (tester) async {
    await abrir(tester,
        obra: _obra(imagenes: const [
          'http://localhost/a.png',
          'http://localhost/b.png'
        ]));
    final puntos = find.descendant(
        of: find.byType(PageDots), matching: find.byType(AnimatedContainer));
    await tester.tap(puntos.last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Ver'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('2 / 2'), findsOneWidget,
        reason: 'el zoom abre en la imagen elegida');
  });

  group('permisos de gestión', () {
    testWidgets('un comprador no ve eliminar ni edita', (tester) async {
      await abrir(tester, rol: 'comprador');
      expect(find.byTooltip('Eliminar obra'), findsNothing);
      expect(find.text('Editar obra'), findsNothing);
      expect(find.text('Agregar al carrito'), findsOneWidget);
    });

    testWidgets('el administrador puede gestionar cualquier obra',
        (tester) async {
      await abrir(tester, rol: 'admin');
      expect(find.byTooltip('Eliminar obra'), findsOneWidget);
      expect(find.text('Editar obra'), findsOneWidget);
    });

    testWidgets('el artista pide su perfil y gestiona solo si el slug coincide',
        (tester) async {
      await abrir(tester, rol: 'artista', perfilAlCargar: true);
      expect(perfil.cargas, 1, reason: 'se pide una sola vez');
      expect(find.byTooltip('Eliminar obra'), findsOneWidget);
      expect(find.text('Editar obra'), findsOneWidget);
    });

    testWidgets('un artista con otro slug no gestiona la obra', (tester) async {
      await abrir(tester,
          rol: 'artista', obra: _obra(slug: 'otro'), perfilAlCargar: true);
      expect(find.byTooltip('Eliminar obra'), findsNothing);
    });

    testWidgets('si el perfil ya está cargado no lo vuelve a pedir',
        (tester) async {
      await abrir(
        tester,
        rol: 'artista',
        estadoPerfil: ProfileState(profile: covbPerfil(id: 'ana-diaz')),
      );
      expect(perfil.cargas, 0);
      expect(find.byTooltip('Eliminar obra'), findsOneWidget);
    });
  });

  group('eliminar', () {
    testWidgets('si se sale mientras se elimina, no pasa nada', (tester) async {
      await abrir(tester, rol: 'admin');
      final puerta = Completer<void>();
      artworks.puerta = puerta.future;
      await tester.tap(find.byTooltip('Eliminar obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pump();

      Navigator.of(tester.element(find.byType(ArtworkDetailBody))).pop();
      await tester.pumpAndSettle();
      puerta.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('confirmar elimina la obra y cierra el detalle',
        (tester) async {
      await abrir(tester, rol: 'admin');
      await tester.tap(find.byTooltip('Eliminar obra'));
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar esta obra?'), findsOneWidget);
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(artworks.llamadas, ['delete:7']);
      expect(find.text('inicio'), findsOneWidget);
    });

    testWidgets('cancelar no elimina nada', (tester) async {
      await abrir(tester, rol: 'admin');
      await tester.tap(find.byTooltip('Eliminar obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(artworks.llamadas, isEmpty);
      expect(find.text('Máscara del Carnaval'), findsOneWidget);
    });

    testWidgets('si falla avisa y se queda en el detalle', (tester) async {
      await abrir(tester, rol: 'admin', borrarOk: false);
      await tester.tap(find.byTooltip('Eliminar obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(find.text('No se pudo eliminar la obra.'), findsOneWidget);
      expect(find.text('Máscara del Carnaval'), findsOneWidget);
    });
  });
}
