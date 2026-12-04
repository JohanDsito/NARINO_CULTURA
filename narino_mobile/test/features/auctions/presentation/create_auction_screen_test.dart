import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/faltan_datos_para_vender.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/auctions/domain/auction_model.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/auctions/data/auctions_repository.dart';
import 'package:narino_cultura/features/auctions/presentation/providers/auctions_provider.dart';
import 'package:narino_cultura/features/auctions/presentation/screens/create_auction_screen.dart';

import '../support/auc_artwork_factory.dart';
import '../support/auc_install_fake_path_provider.dart';
import '../support/auc_model_factory.dart';
import '../support/auc_pump_app.dart';

class _MockRepo extends Mock implements AuctionsRepository {}

void main() {
  late _MockRepo repo;

  setUpAll(() {
    registerFallbackValue(DateTime(2026));
  });
  setUp(() => repo = _MockRepo());

  Future<void> abrir(
    WidgetTester tester, {
    Completer<List<ArtworkModel>>? obras,
    String? falla,
    List<ArtworkModel>? lista,
    bool pushed = false,
  }) =>
      aucPumpApp(
        tester,
        CreateAuctionScreen(key: UniqueKey()),
        height: 1800,
        // Ancho extra: la fuente de prueba (Ahem) es más ancha que la real.
        width: 430,
        pushed: pushed,
        overrides: [
          auctionsRepositoryProvider.overrideWithValue(repo),
          myArtworksForAuctionProvider.overrideWith((ref) async {
            if (falla != null) throw falla;
            if (obras != null) return obras.future;
            return lista ?? [aucArtwork()];
          }),
        ],
      );

  Finder campoPrecio() => find.widgetWithText(TextField, 'Precio base');

  Future<void> enviar(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Enviar a revisión'));
    await tester.tap(find.text('Enviar a revisión'));
    await aucSettle(tester);
  }

  testWidgets('muestra obras disponibles, duraciones y fecha de fin',
      (tester) async {
    await abrir(tester,
        lista: [aucArtwork(titulo: 'Cóndor'), aucArtwork(id: 'o2', titulo: 'Luna')]);

    expect(find.text('Abrir subasta'), findsOneWidget);
    expect(find.text('Cóndor'), findsOneWidget);
    expect(find.text('Luna'), findsOneWidget);
    for (final d in ['1 día', '3 días', '7 días', '14 días', '30 días']) {
      expect(find.text(d), findsOneWidget);
    }
    expect(find.textContaining('Empieza: '), findsOneWidget);
    expect(find.textContaining('Termina: '), findsOneWidget);
  });

  testWidgets('una obra con foto la muestra en la opción', (tester) async {
    installAucFakePathProvider();
    await abrir(tester, lista: [
      aucArtwork(titulo: 'Con foto', imagenes: ['https://img.test/a.png'])
    ]);
    expect(find.byType(CachedNetworkImage), findsOneWidget);
  });

  testWidgets('cambiar la duración mueve la fecha de término', (tester) async {
    await abrir(tester);
    final antes = (tester.widget<Text>(find.textContaining('Termina: '))).data;

    await tester.tap(find.text('30 días'));
    await tester.pump();

    final despues =
        (tester.widget<Text>(find.textContaining('Termina: '))).data;
    expect(despues, isNot(antes));
    expect(
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '30 días'))
            .selected,
        isTrue);
  });

  testWidgets('elegir una obra la marca y propone su precio como base',
      (tester) async {
    await abrir(tester, lista: [aucArtwork(titulo: 'Cóndor', precio: 320000)]);

    await tester.tap(find.text('Cóndor'));
    await tester.pump();

    expect(tester.widget<TextField>(campoPrecio()).controller!.text, '320000');
  });

  testWidgets('no pisa un precio ya escrito al elegir otra obra',
      (tester) async {
    await abrir(tester, lista: [
      aucArtwork(titulo: 'Cóndor', precio: 320000),
      aucArtwork(id: 'o2', titulo: 'Sin precio', precio: null),
    ]);

    await tester.enterText(campoPrecio(), '150000');
    await tester.tap(find.text('Cóndor'));
    await tester.pump();
    expect(tester.widget<TextField>(campoPrecio()).controller!.text, '150000');

    await tester.tap(find.text('Sin precio'));
    await tester.pump();
    expect(tester.widget<TextField>(campoPrecio()).controller!.text, '150000');
  });

  group('validaciones', () {
    testWidgets('sin obra ni precio pide ambos y no llama al API',
        (tester) async {
      await abrir(tester);
      await enviar(tester);

      expect(find.text('Para continuar, elige una obra y escribe un precio base.'),
          findsOneWidget);
      verifyNever(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: any(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          ));
    });

    testWidgets('con obra pero sin precio pide el precio', (tester) async {
      await abrir(tester,
          lista: [aucArtwork(titulo: 'Sin precio', precio: null)]);
      await tester.tap(find.text('Sin precio'));
      await tester.pump();
      await enviar(tester);

      expect(find.text('Para continuar, escribe un precio base.'),
          findsOneWidget);
    });

    testWidgets('con precio pero sin obra pide elegir la obra', (tester) async {
      await abrir(tester);
      await tester.enterText(campoPrecio(), '200000');
      await enviar(tester);

      expect(find.text('Para continuar, elige una obra.'), findsOneWidget);
    });

    testWidgets('el campo de precio solo acepta dígitos', (tester) async {
      await abrir(tester);
      await tester.enterText(campoPrecio(), '12a.5 b');
      expect(tester.widget<TextField>(campoPrecio()).controller!.text, '125');
    });
  });

  group('envío', () {
    testWidgets(
        'MO-EXP-02: 10.000.000.000 de precio base avisa con el texto de la web y no llama; 9.999.999.999 sí crea',
        (tester) async {
      when(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: any(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          )).thenAnswer((_) async => aucModel(id: 'nueva'));
      await abrir(tester, lista: [aucArtwork(id: 'obra-7', titulo: 'Cóndor')]);
      await tester.tap(find.text('Cóndor'));

      await tester.enterText(campoPrecio(), '10000000000');
      await enviar(tester);
      expect(find.text(r'El precio base no puede pasar de $9.999.999.999'),
          findsOneWidget);
      verifyNever(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: any(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          ));

      await tester.enterText(campoPrecio(), '9999999999');
      await enviar(tester);
      final captured = verify(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: captureAny(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          )).captured;
      expect(captured, [9999999999.0]);
    });

    testWidgets('crea la subasta con los datos elegidos y abre su detalle',
        (tester) async {
      when(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: any(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          )).thenAnswer((_) async => aucModel(id: 'nueva'));
      await abrir(tester, lista: [aucArtwork(id: 'obra-7', titulo: 'Cóndor')]);

      await tester.tap(find.text('Cóndor'));
      await tester.enterText(campoPrecio(), '250000');
      await tester.tap(find.text('14 días'));
      await enviar(tester);

      final captured = verify(() => repo.createAuction(
            obraId: captureAny(named: 'obraId'),
            precioBase: captureAny(named: 'precioBase'),
            duracionDias: captureAny(named: 'duracionDias'),
            fechaInicio: captureAny(named: 'fechaInicio'),
          )).captured;
      expect(captured[0], 'obra-7');
      expect(captured[1], 250000.0);
      expect(captured[2], 14);
      final inicio = captured[3] as DateTime;
      expect(inicio.hour, 18);
      expect(inicio.isAfter(DateTime.now()), isTrue);
      expect(find.text('ruta:/auctions/nueva'), findsOneWidget);
    });

    testWidgets('si se sale mientras se envía, no pasa nada', (tester) async {
      final gate = Completer<AuctionModel>();
      when(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: any(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          )).thenAnswer((_) => gate.future);
      await abrir(tester, pushed: true);
      await tester.tap(find.text('Cóndor'));
      await tester.enterText(campoPrecio(), '250000');
      await tester.ensureVisible(find.text('Enviar a revisión'));
      await tester.tap(find.text('Enviar a revisión'));
      await tester.pump();

      GoRouter.of(tester.element(find.byType(CreateAuctionScreen))).pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      gate.complete(aucModel(id: 'nueva'));
      await aucSettle(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('ruta:/auctions/nueva'), findsNothing);
    });

    testWidgets('si el servidor falla muestra el error y deja reintentar',
        (tester) async {
      when(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: any(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          )).thenThrow('Ya tienes una subasta con esta obra.');
      await abrir(tester);

      await tester.tap(find.text('Cóndor'));
      await tester.pump();
      await enviar(tester);

      expect(find.text('Ya tienes una subasta con esta obra.'),
          findsOneWidget);
      // Sigue en el formulario.
      expect(find.text('Enviar a revisión'), findsOneWidget);
    });

    // V-0037: sin datos de pago o envíos el backend no abre la subasta; se dice qué falta y se lleva a completarlo
    testWidgets('sin datos para vender dice qué falta y lleva a completarlo', (tester) async {
      when(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: any(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          )).thenThrow(const FaltanDatosParaVender(
          'Para vender, primero completa tus datos de pago y tus envíos en tu perfil.',
          ['payout_account', 'shipping']));
      await abrir(tester);

      await tester.tap(find.text('Cóndor'));
      await tester.pump();
      await enviar(tester);

      expect(find.text('Para vender, primero completa tus datos de pago y tus envíos en tu perfil.'),
          findsOneWidget);
      await tester.ensureVisible(find.text('Completa tus datos para vender'));
      await tester.tap(find.text('Completa tus datos para vender'));
      await aucSettle(tester);
      expect(find.text('ruta:/profile/payout-account'), findsOneWidget);
    });

    testWidgets('el aviso de lo que falta se quita al reintentar', (tester) async {
      var intento = 0;
      when(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: any(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          )).thenAnswer((_) async {
        if (intento++ == 0) {
          throw const FaltanDatosParaVender('Para vender, primero configura tus envíos.', ['shipping']);
        }
        throw 'Ya tienes una subasta con esta obra.';
      });
      await abrir(tester);
      await tester.tap(find.text('Cóndor'));
      await tester.pump();
      await enviar(tester);
      expect(find.text('Completa tus datos para vender'), findsOneWidget);

      await enviar(tester);
      expect(find.text('Completa tus datos para vender'), findsNothing);
      expect(find.text('Ya tienes una subasta con esta obra.'), findsOneWidget);
    });

    testWidgets('dos toques seguidos abren una sola subasta', (tester) async {
      final gate = Completer<AuctionModel>();
      when(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: any(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          )).thenAnswer((_) => gate.future);
      await abrir(tester);
      await tester.tap(find.text('Cóndor'));
      await tester.pump();
      await tester.ensureVisible(find.text('Enviar a revisión'));
      await tester.tap(find.text('Enviar a revisión'));
      await tester.tap(find.text('Enviar a revisión'));
      gate.complete(aucModel(id: 'nueva'));
      await aucSettle(tester);
      verify(() => repo.createAuction(
            obraId: any(named: 'obraId'),
            precioBase: any(named: 'precioBase'),
            duracionDias: any(named: 'duracionDias'),
            fechaInicio: any(named: 'fechaInicio'),
          )).called(1);
    });
  });

  group('selector de inicio', () {
    testWidgets('elegir fecha y hora actualiza "Empieza"', (tester) async {
      await abrir(tester);
      final antes = tester.widget<Text>(find.textContaining('Empieza: ')).data;

      await tester.tap(find.textContaining('Empieza: '));
      await aucSettle(tester);
      // Selector de fecha: elegir otro día del mes y aceptar.
      final hoy = DateTime.now();
      final otroDia = hoy.day >= 27 ? 3 : hoy.day + 2;
      if (hoy.day >= 27) {
        await tester.tap(find.byIcon(Icons.chevron_right));
        await aucSettle(tester);
      }
      await tester.tap(find.text('$otroDia').last);
      await tester.tap(find.text('OK'));
      await aucSettle(tester);
      // Selector de hora: aceptar la hora propuesta.
      await tester.tap(find.text('OK'));
      await aucSettle(tester);

      final despues =
          tester.widget<Text>(find.textContaining('Empieza: ')).data;
      expect(despues, isNot(antes));
    });

    testWidgets('cancelar el selector de fecha no cambia nada',
        (tester) async {
      await abrir(tester);
      final antes = tester.widget<Text>(find.textContaining('Empieza: ')).data;

      await tester.tap(find.textContaining('Empieza: '));
      await aucSettle(tester);
      await tester.tap(find.text('Cancel'));
      await aucSettle(tester);

      expect(tester.widget<Text>(find.textContaining('Empieza: ')).data, antes);
    });

    testWidgets('si se quita la pantalla con el selector de hora abierto, '
        'al aceptar no pasa nada', (tester) async {
      tester.view.physicalSize = const Size(430 * 3, 1800 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          auctionsRepositoryProvider.overrideWithValue(repo),
          myArtworksForAuctionProvider
              .overrideWith((ref) async => [aucArtwork()]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => CreateAuctionScreen(key: UniqueKey()))),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await aucSettle(tester);
      await tester.tap(find.textContaining('Empieza: '));
      await aucSettle(tester);
      await tester.tap(find.text('OK')); // acepta la fecha propuesta
      await aucSettle(tester);
      expect(find.byType(TimePickerDialog), findsOneWidget);

      // Algo (sesión expirada, una notificación) quita la pantalla de abajo.
      final pantalla =
          ModalRoute.of(tester.element(find.byType(CreateAuctionScreen)))!;
      Navigator.of(tester.element(find.byType(CreateAuctionScreen)))
          .removeRoute(pantalla);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CreateAuctionScreen), findsNothing);
      await tester.tap(find.text('OK')); // acepta la hora
      await aucSettle(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(TimePickerDialog), findsNothing);
    });

    testWidgets('cancelar solo la hora conserva la hora anterior',
        (tester) async {
      await abrir(tester);

      await tester.tap(find.textContaining('Empieza: '));
      await aucSettle(tester);
      await tester.tap(find.text('OK')); // acepta la fecha propuesta
      await aucSettle(tester);
      await tester.tap(find.text('Cancel')); // cancela la hora
      await aucSettle(tester);

      // Se conserva la hora 18:00 que venía por defecto.
      expect(tester.widget<Text>(find.textContaining('Empieza: ')).data,
          contains('18:00'));
    });
  });

  group('lista de obras', () {
    testWidgets('mientras carga muestra un indicador', (tester) async {
      final gate = Completer<List<ArtworkModel>>();
      await abrir(tester, obras: gate);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      gate.complete([aucArtwork()]);
      await aucSettle(tester);
      expect(find.text('Cóndor'), findsOneWidget);
    });

    testWidgets('sin obras disponibles lo explica', (tester) async {
      await abrir(tester, lista: const []);
      expect(find.textContaining('No tienes obras disponibles'),
          findsOneWidget);
    });

    testWidgets('si falla la carga muestra el error', (tester) async {
      await abrir(tester, falla: 'No se pudo cargar tu perfil.');
      expect(find.text('No se pudo cargar tu perfil.'), findsOneWidget);
    });
  });

  testWidgets('la X cierra la pantalla', (tester) async {
    await abrir(tester, pushed: true);
    expect(find.text('Abrir subasta'), findsOneWidget);

    await tester.tap(find.byTooltip('Cerrar'));
    await aucSettle(tester);
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('inicio'), findsOneWidget);
    expect(find.text('Abrir subasta'), findsNothing);
  });
}
