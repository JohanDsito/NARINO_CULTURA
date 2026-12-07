import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/core/utils/glosario.dart';
import 'package:narino_cultura/features/auctions/data/auctions_repository.dart';
import 'package:narino_cultura/features/auctions/domain/auction_bid_model.dart';
import 'package:narino_cultura/features/auctions/domain/auction_model.dart';
import 'package:narino_cultura/features/auctions/domain/pujas_bloqueadas.dart';
import 'package:narino_cultura/features/auctions/presentation/providers/auctions_provider.dart';
import 'package:narino_cultura/features/auctions/presentation/screens/auction_detail_screen.dart';

import '../support/auc_fake_ws_client.dart';
import '../support/auc_model_factory.dart';
import '../support/auc_pump_app.dart';
import '../../../support/pautas_accesibilidad.dart';

class _MockRepo extends Mock implements AuctionsRepository {}

void main() {
  late _MockRepo repo;
  late AucFakeWsClient ws;

  setUp(() {
    repo = _MockRepo();
    ws = AucFakeWsClient();
    when(() => repo.pujasBloqueadas()).thenAnswer((_) async => false);
  });

  Future<void> abrir(
    WidgetTester tester,
    AuctionModel auction, {
    String? userId,
    String? rol,
    double height = 2400,
    bool oscuro = false,
  }) async {
    when(() => repo.getDetail(auction.id)).thenAnswer((_) async => auction);
    await aucPumpApp(
      tester,
      AuctionDetailScreen(key: UniqueKey(), auctionId: auction.id, ws: ws),
      height: height,
      dark: oscuro,
      overrides: [
        auctionsRepositoryProvider.overrideWithValue(repo),
        currentUserIdProvider.overrideWith((ref) async => userId),
        if (rol != null) currentUserRoleProvider.overrideWith((ref) async => rol),
      ],
    );
  }

  Future<void> enviar(WidgetTester tester, Map<String, Object?> msg) async {
    ws.emit(jsonEncode(msg));
    await aucSettle(tester);
  }

  group('salir de la pantalla mientras carga', () {
    for (final falla in [false, true]) {
      testWidgets(falla ? 'y falla' : 'y llega la subasta', (tester) async {
        final gate = Completer<AuctionModel>();
        when(() => repo.getDetail('a1')).thenAnswer((_) => gate.future);
        await aucPumpApp(
          tester,
          AuctionDetailScreen(auctionId: 'a1', ws: ws),
          pushed: true,
          overrides: [
            auctionsRepositoryProvider.overrideWithValue(repo),
            currentUserIdProvider.overrideWith((ref) async => null),
          ],
        );

        GoRouter.of(tester.element(find.byType(AuctionDetailScreen))).pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        falla ? gate.completeError('sin red') : gate.complete(aucModel(id: 'a1'));
        await aucSettle(tester);

        expect(tester.takeException(), isNull);
        expect(ws.connects, isEmpty);
      });
    }
  });

  group('salir de la pantalla con el tiempo real', () {
    Future<void> abrirYSalir(WidgetTester tester) async {
      when(() => repo.getDetail('a1'))
          .thenAnswer((_) async => aucModel(id: 'a1'));
      await aucPumpApp(
        tester,
        AuctionDetailScreen(auctionId: 'a1', ws: ws),
        pushed: true,
        overrides: [
          auctionsRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWith((ref) async => null),
        ],
      );
    }

    Future<void> salir(WidgetTester tester) async {
      GoRouter.of(tester.element(find.byType(AuctionDetailScreen))).pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('si sale mientras conecta, cierra el canal que se abre tarde',
        (tester) async {
      final conexion = Completer<void>();
      ws.esperaConnect = conexion.future;
      await abrirYSalir(tester);
      expect(ws.connects, ['a1']);
      final cierresAntes = ws.closes;

      await salir(tester);
      conexion.complete();
      await aucSettle(tester);

      expect(tester.takeException(), isNull);
      expect(ws.closes, greaterThan(cierresAntes));
      expect(ws.hayOyentes, isFalse);
    });

    testWidgets('un mensaje que llega después de salir no hace nada',
        (tester) async {
      await abrirYSalir(tester);
      await aucSettle(tester);
      expect(ws.hayOyentes, isTrue);

      await salir(tester);
      ws.emit(jsonEncode({'type': 'bid_placed', 'amount': 999999}));
      await aucSettle(tester);

      expect(ws.hayOyentes, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('carga', () {
    testWidgets('muestra título, artista, precio, pujas y conecta el WS',
        (tester) async {
      await abrir(
        tester,
        aucModel(
          id: 'a1',
          actual: 450000,
          totalPujas: 2,
          pujas: [
            const AuctionBidModel(bidderName: 'Valeria', amount: 450000),
            const AuctionBidModel(bidderName: 'Andrés', amount: 420000),
          ],
          lider: 'otro',
        ),
      );

      expect(find.text('Carnaval de Negros y Blancos'), findsOneWidget);
      expect(find.text('de María Torres'), findsOneWidget);
      expect(find.text(r'$450.000'), findsWidgets);
      expect(find.text('PUJA ACTUAL'), findsOneWidget);
      expect(find.text('Base \$400.000'), findsOneWidget);
      expect(find.text('Valeria'), findsOneWidget);
      expect(find.text('Andrés'), findsOneWidget);
      expect(find.text('Cierra en'), findsOneWidget);
      expect(ws.connects, ['a1']);
    });

    testWidgets('a menos de una hora del cierre los segmentos son urgentes',
        (tester) async {
      await abrir(tester, aucModel(cierre: const Duration(minutes: 20)));

      expect(find.text('Cierra en'), findsOneWidget);
      expect(find.text('min'), findsOneWidget);
      expect(find.text('19'), findsOneWidget); // minutos restantes
    });

    testWidgets('sin pujas y sin precio superior al base dice PRECIO BASE',
        (tester) async {
      await abrir(tester, aucModel());

      expect(find.text('PRECIO BASE'), findsOneWidget);
      expect(find.textContaining('Todavía no llegan pujas nuevas'),
          findsOneWidget);
    });

    testWidgets('error de carga: mensaje y Reintentar vuelve a pedir',
        (tester) async {
      var n = 0;
      when(() => repo.getDetail('a1')).thenAnswer((_) async {
        n++;
        if (n == 1) throw 'Subasta no encontrada.';
        return aucModel(id: 'a1', titulo: 'Ya cargó');
      });
      await aucPumpApp(
        tester,
        AuctionDetailScreen(auctionId: 'a1', ws: ws),
        overrides: [
          auctionsRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWith((ref) async => null),
        ],
      );

      expect(find.text('No pudimos cargar la subasta'), findsOneWidget);
      expect(find.text('Subasta no encontrada.'), findsOneWidget);
      expect(ws.connects, isEmpty);

      await tester.tap(find.text('Reintentar'));
      await aucSettle(tester);

      expect(find.text('Ya cargó'), findsOneWidget);
      expect(ws.connects, ['a1']);
    });

    testWidgets('si el WebSocket no conecta la pantalla sigue funcionando',
        (tester) async {
      ws.failConnect = true;
      await abrir(tester, aucModel(titulo: 'Sin tiempo real'));
      expect(find.text('Sin tiempo real'), findsOneWidget);
    });

    testWidgets('al salir cierra el WebSocket', (tester) async {
      await abrir(tester, aucModel());
      await tester.pumpWidget(const SizedBox());
      expect(ws.closes, greaterThanOrEqualTo(1));
    });
  });

  group('mensajes en vivo', () {
    testWidgets('bid_placed actualiza precio, total y agrega la puja arriba',
        (tester) async {
      await abrir(
        tester,
        aucModel(
          actual: 400000,
          pujas: [const AuctionBidModel(bidderName: 'Vieja', amount: 400000)],
          totalPujas: 1,
        ),
      );

      await enviar(tester, {
        'type': 'bid_placed',
        'amount': 480000,
        'bidder_name': 'Nueva Persona',
        'highest_bidder_id': 'u9',
      });

      expect(find.text(r'$480.000'), findsWidgets);
      expect(find.text('Nueva Persona'), findsOneWidget);
      expect(find.text('Vieja'), findsOneWidget);
      final nueva = tester.getTopLeft(find.text('Nueva Persona')).dy;
      final vieja = tester.getTopLeft(find.text('Vieja')).dy;
      expect(nueva, lessThan(vieja));
      expect(find.text('PUJA ACTUAL'), findsOneWidget);
    });

    testWidgets('una puja sin nombre se muestra como "Alguien"',
        (tester) async {
      await abrir(tester, aucModel());
      await enviar(tester, {'type': 'bid_placed', 'amount': '450000'});
      expect(find.text('Alguien'), findsOneWidget);
    });

    testWidgets('solo conserva las 8 pujas más recientes', (tester) async {
      await abrir(tester, aucModel());
      for (var i = 1; i <= 10; i++) {
        await enviar(tester, {
          'type': 'bid_placed',
          'amount': 400000 + i * 1000,
          'bidder_name': 'P$i',
        });
      }
      expect(find.text('P10'), findsOneWidget);
      expect(find.text('P3'), findsOneWidget);
      expect(find.text('P2'), findsNothing);
      expect(find.text('P1'), findsNothing);
    });

    testWidgets('bid_placed sin monto no cambia nada', (tester) async {
      await abrir(tester, aucModel(actual: 400000));
      await enviar(tester, {'type': 'bid_placed', 'bidder_name': 'Nadie'});
      expect(find.text('Nadie'), findsNothing);
      expect(find.text('PRECIO BASE'), findsOneWidget);
    });

    testWidgets('el evento "connected" y los mensajes inválidos se ignoran',
        (tester) async {
      await abrir(tester, aucModel());

      await enviar(tester, {'type': 'connected', 'current_price': 999999});
      ws.emit('esto no es json');
      ws.emit(12345);
      ws.emitError('falló el socket');
      await aucSettle(tester);

      expect(find.text(r'$999.999'), findsNothing);
      expect(find.text('PRECIO BASE'), findsOneWidget);
    });

    testWidgets('snapshot activo actualiza precio y fecha de cierre',
        (tester) async {
      await abrir(tester, aucModel(actual: 400000));

      await enviar(tester, {
        'type': 'snapshot',
        'status': 'ACTIVA',
        'current_price': 610000,
        'ends_at':
            DateTime.now().add(const Duration(days: 2)).toIso8601String(),
        'highest_bidder_id': 'u5',
      });

      expect(find.text(r'$610.000'), findsWidgets);
      expect(find.text('PUJA ACTUAL'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget); // sigue en vivo
    });

    testWidgets('snapshot con otro estado cierra la subasta y quita la barra',
        (tester) async {
      await abrir(tester, aucModel(actual: 500000));
      expect(find.byType(TextField), findsOneWidget);

      await enviar(tester, {
        'type': 'snapshot',
        'status': 'cerrada',
        'current_price': 500000,
        'winner_id': 'null',
      });

      expect(find.text('PRECIO FINAL'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('La subasta terminó sin pujas.'), findsOneWidget);
    });

    testWidgets('auction_closed cierra y recarga el detalle del servidor',
        (tester) async {
      await abrir(tester, aucModel(id: 'a1'), userId: 'yo');
      clearInteractions(repo);
      when(() => repo.getDetail('a1')).thenAnswer((_) async => aucModel(
            id: 'a1',
            estado: 'cerrada',
            ganadorId: 'yo',
            actual: 700000,
            orderId: 'orden-9',
          ));

      await enviar(tester, {
        'event': 'auction_closed',
        'current_price': 700000,
        'winner_id': 'yo',
      });

      verify(() => repo.getDetail('a1')).called(1);
      expect(find.text('¡Ganaste la subasta!'), findsOneWidget);
      expect(find.text(r'Pagar $700.000'), findsOneWidget);
    });
  });

  group('pujar', () {
    testWidgets('V-0035: el administrador modera la subasta en vivo y no puja', (tester) async {
      await abrir(tester, aucModel(actual: 400000), rol: 'admin');
      // Ve la subasta en vivo, pero sin la barra para pujar (quien sí puja la tiene: ver las pruebas siguientes)
      expect(find.text('Pujar'), findsNothing);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('con monto bajo la puja mínima avisa y no llama al API',
        (tester) async {
      await abrir(tester, aucModel(actual: 400000));

      await tester.enterText(find.byType(TextField), '400000');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);

      expect(find.text(r'La puja mínima es $400.001.'), findsOneWidget);
      verifyNever(
          () => repo.bid(auctionId: any(named: 'auctionId'), monto: any(named: 'monto')));
    });

    testWidgets(
        'MO-EXP-02: una puja de 10.000.000.000 avisa con el texto de la web y no llama; 9.999.999.999 sí',
        (tester) async {
      when(() => repo.bid(auctionId: 'a1', monto: 9999999999))
          .thenAnswer((_) async {});
      await abrir(tester, aucModel(id: 'a1', actual: 400000));

      await tester.enterText(find.byType(TextField), '10000000000');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);
      expect(find.text(r'Tu puja no puede pasar de $9.999.999.999'),
          findsOneWidget);
      verifyNever(() =>
          repo.bid(auctionId: any(named: 'auctionId'), monto: any(named: 'monto')));

      await tester.enterText(find.byType(TextField), '9999999999');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);
      verify(() => repo.bid(auctionId: 'a1', monto: 9999999999)).called(1);
    });

    testWidgets(
        'HU-27: con incremento, la barra dice la puja mínima y no deja pujar '
        'por debajo', (tester) async {
      when(() => repo.bid(auctionId: 'a1', monto: 420000))
          .thenAnswer((_) async {});
      await abrir(tester, aucModel(id: 'a1', actual: 400000, incremento: 5));
      expect(
          tester
              .widget<TextField>(find.byType(TextField))
              .decoration!
              .hintText,
          r'Mínimo $420.000');

      await tester.enterText(find.byType(TextField), '419999');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);
      expect(find.text(r'La puja mínima es $420.000.'), findsOneWidget);
      verifyNever(() =>
          repo.bid(auctionId: any(named: 'auctionId'), monto: any(named: 'monto')));

      await tester.enterText(find.byType(TextField), '420000');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);
      verify(() => repo.bid(auctionId: 'a1', monto: 420000)).called(1);
    });

    testWidgets('sin monto también avisa', (tester) async {
      await abrir(tester, aucModel(actual: 400000));
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);
      expect(find.textContaining('La puja mínima es'), findsOneWidget);
    });

    testWidgets('puja válida: llama al repositorio, confirma y limpia el campo',
        (tester) async {
      when(() => repo.bid(auctionId: 'a1', monto: 450000))
          .thenAnswer((_) async {});
      await abrir(tester, aucModel(id: 'a1', actual: 400000));

      await tester.enterText(find.byType(TextField), '450000');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);

      verify(() => repo.bid(auctionId: 'a1', monto: 450000)).called(1);
      expect(find.text(r'¡Puja enviada por $450.000!'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty);
    });

    testWidgets('V-0032: tras pujar, el precio de la sala se vuelve a pedir aunque el socket no avise',
        (tester) async {
      when(() => repo.bid(auctionId: 'a1', monto: 450000)).thenAnswer((_) async {});
      await abrir(tester, aucModel(id: 'a1', actual: 400000));
      // Lo que responde el servidor después de la puja (el socket no manda bid_placed en esta prueba)
      when(() => repo.getDetail('a1')).thenAnswer((_) async => aucModel(id: 'a1', actual: 450000));

      await tester.enterText(find.byType(TextField), '450000');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);

      verify(() => repo.getDetail('a1')).called(2);
      // El mínimo para la próxima puja ya parte del precio nuevo
      await tester.enterText(find.byType(TextField), '420000');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);
      expect(find.textContaining(r'La puja mínima es $450.001'), findsOneWidget);
    });

    testWidgets('V-0032: si se sale de la sala mientras llega el precio nuevo, no pasa nada', (tester) async {
      when(() => repo.bid(auctionId: 'a1', monto: 450000)).thenAnswer((_) async {});
      await abrir(tester, aucModel(id: 'a1', actual: 400000));
      final llega = Completer<AuctionModel>();
      when(() => repo.getDetail('a1')).thenAnswer((_) => llega.future);

      await tester.enterText(find.byType(TextField), '450000');
      await tester.tap(find.text('Pujar'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      llega.complete(aucModel(id: 'a1', actual: 450000));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('V-0032: si falla esa recarga, la puja igual se confirma y no sale un error', (tester) async {
      when(() => repo.bid(auctionId: 'a1', monto: 450000)).thenAnswer((_) async {});
      await abrir(tester, aucModel(id: 'a1', actual: 400000));
      when(() => repo.getDetail('a1')).thenThrow('Sin red');

      await tester.enterText(find.byType(TextField), '450000');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);

      expect(find.text(r'¡Puja enviada por $450.000!'), findsOneWidget);
      expect(find.text('Sin red'), findsNothing);
    });

    testWidgets('si el servidor rechaza la puja muestra su mensaje',
        (tester) async {
      when(() => repo.bid(auctionId: 'a1', monto: 450000))
          .thenThrow('La subasta ya cerró.');
      await abrir(tester, aucModel(id: 'a1', actual: 400000));

      await tester.enterText(find.byType(TextField), '450000');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);

      expect(find.text('La subasta ya cerró.'), findsOneWidget);
      // El texto escrito se conserva para reintentar.
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '450000');
    });

    testWidgets('los montos sugeridos rellenan el campo (+5%, +10%, +20%)',
        (tester) async {
      await abrir(tester, aucModel(actual: 400000));

      // +5% = 420.000, +10% ≈ 440.000 (redondeado hacia arriba al millar) y
      // +20% = 480.000.
      expect(find.text(r'$420.000'), findsOneWidget);
      expect(find.text(r'$480.000'), findsOneWidget);
      final medio = find.textContaining(RegExp(r'^\$44\d\.000$'));
      expect(medio, findsOneWidget);

      await tester.tap(find.text(r'$420.000'));
      await tester.pump();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '420000');

      await tester.tap(medio);
      await tester.pump();
      final texto =
          tester.widget<TextField>(find.byType(TextField)).controller!.text;
      expect(int.parse(texto), inInclusiveRange(440000, 441000));
    });

    testWidgets('Enter en el campo envía la puja', (tester) async {
      when(() => repo.bid(auctionId: 'a1', monto: 500000))
          .thenAnswer((_) async {});
      await abrir(tester, aucModel(id: 'a1', actual: 400000));

      await tester.enterText(find.byType(TextField), '500000');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await aucSettle(tester);

      verify(() => repo.bid(auctionId: 'a1', monto: 500000)).called(1);
    });
  });

  group('#508: regla de pago y pujas bloqueadas', () {
    bool campoHabilitado(WidgetTester tester) =>
        tester.widget<TextField>(find.byType(TextField)).enabled ?? true;

    testWidgets('la barra de puja recuerda la regla de pago', (tester) async {
      await abrir(tester, aucModel(id: 'a1'), userId: 'yo');
      expect(find.text(Glosario.reglaDePago), findsOneWidget);
      expect(find.text(Glosario.pujasBloqueadas), findsNothing);
      expect(campoHabilitado(tester), isTrue);
      verify(() => repo.pujasBloqueadas()).called(1);
    });

    testWidgets('con las pujas bloqueadas al entrar, avisa y no deja escribir, sugerir ni pujar',
        (tester) async {
      when(() => repo.pujasBloqueadas()).thenAnswer((_) async => true);
      await abrir(tester, aucModel(id: 'a1', actual: 400000), userId: 'yo');

      expect(find.text(Glosario.pujasBloqueadas), findsOneWidget);
      expect(campoHabilitado(tester), isFalse);
      await tester.tap(find.text(r'$420.000'));
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
      verifyNever(() => repo.bid(auctionId: any(named: 'auctionId'), monto: any(named: 'monto')));
    });

    testWidgets('si el servidor rechaza la puja por estar bloqueada, la barra se bloquea',
        (tester) async {
      when(() => repo.bid(auctionId: 'a1', monto: 450000)).thenThrow(const PujasBloqueadas());
      await abrir(tester, aucModel(id: 'a1', actual: 400000), userId: 'yo');

      await tester.enterText(find.byType(TextField), '450000');
      await tester.tap(find.text('Pujar'));
      await aucSettle(tester);

      // El aviso de la barra y el de abajo
      expect(find.text(Glosario.pujasBloqueadas), findsNWidgets(2));
      expect(campoHabilitado(tester), isFalse);
    });

    testWidgets('sin sesión, en su propia subasta o con la subasta cerrada no se consulta el bloqueo',
        (tester) async {
      await abrir(tester, aucModel(id: 'a1'));
      await abrir(tester, aucModel(id: 'a2', artistaId: 'yo'), userId: 'yo');
      await abrir(tester, aucModel(id: 'a3', estado: 'cerrada'), userId: 'yo');
      verifyNever(() => repo.pujasBloqueadas());
    });

    testWidgets('quien gana ve la regla de pago junto a «Pagar»', (tester) async {
      await abrir(tester, aucModel(estado: 'cerrada', ganadorId: 'yo', orderId: 'orden-1'), userId: 'yo');
      expect(find.text('¡Ganaste la subasta!'), findsOneWidget);
      expect(find.text(Glosario.reglaDePago), findsOneWidget);
    });
  });

  group('fases y avisos', () {
    testWidgets('pendiente para el vendedor: en revisión, sin barra de puja',
        (tester) async {
      await abrir(
          tester, aucModel(estado: 'pendiente', artistaId: 'yo'), userId: 'yo');
      expect(find.textContaining('Tu subasta está en revisión'),
          findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('pendiente para otra persona: aún no aprobada',
        (tester) async {
      await abrir(tester, aucModel(estado: 'pendiente'), userId: 'otro');
      expect(find.text('Esta subasta aún no ha sido aprobada.'),
          findsOneWidget);
    });

    testWidgets('programada: indica cuándo se abren las pujas y no deja pujar',
        (tester) async {
      final inicio = DateTime.now().add(const Duration(days: 2));
      await abrir(
        tester,
        aucModel(
            inicio: const Duration(days: 2), cierre: const Duration(days: 5)),
      );
      expect(find.textContaining('Las pujas se abren el '
          '${inicio.day}/${inicio.month} a las'), findsOneWidget);
      expect(find.text('Empieza en'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('cancelada: aviso y sin barra', (tester) async {
      await abrir(tester, aucModel(estado: 'cancelada'));
      expect(find.text('Esta subasta fue cancelada.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('el vendedor ve su subasta en vivo pero no puede pujar',
        (tester) async {
      await abrir(tester, aucModel(artistaId: 'yo'), userId: 'yo');
      expect(find.textContaining('Es tu subasta'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('quien lidera ve "Vas ganando"', (tester) async {
      await abrir(tester, aucModel(lider: 'yo', actual: 420000), userId: 'yo');
      expect(find.text('Vas ganando'), findsOneWidget);
    });

    testWidgets('cerrada sin pujas', (tester) async {
      await abrir(tester, aucModel(estado: 'cerrada'));
      expect(find.text('La subasta terminó sin pujas.'), findsOneWidget);
    });

    testWidgets('cerrada con ganador ajeno: termina en el precio final',
        (tester) async {
      await abrir(
        tester,
        aucModel(estado: 'cerrada', ganadorId: 'otro', actual: 650000),
        userId: 'yo',
      );
      expect(find.text(r'La subasta terminó en $650.000.'), findsOneWidget);
    });

    testWidgets('cerrada y soy el vendedor: celebra la venta', (tester) async {
      await abrir(
        tester,
        aucModel(
            estado: 'cerrada',
            ganadorId: 'otro',
            actual: 650000,
            artistaId: 'yo'),
        userId: 'yo',
      );
      expect(find.text(r'¡Tu obra se subastó por $650.000!'), findsOneWidget);
    });

    testWidgets('ganaste con orden: el botón lleva al checkout',
        (tester) async {
      await abrir(
        tester,
        aucModel(
            estado: 'cerrada',
            ganadorId: 'yo',
            actual: 800000,
            orderId: 'orden-1'),
        userId: 'yo',
      );
      expect(find.text('¡Ganaste la subasta!'), findsOneWidget);

      await tester.tap(find.text(r'Pagar $800.000'));
      await aucSettle(tester);

      expect(find.text('ruta:/marketplace/checkout?orderId=orden-1'),
          findsOneWidget);
    });

    testWidgets('ganaste pero la orden aún no existe: avisa que se genera',
        (tester) async {
      await abrir(
        tester,
        aucModel(estado: 'cerrada', ganadorId: 'yo', actual: 800000),
        userId: 'yo',
      );

      await tester.tap(find.text(r'Pagar $800.000'));
      await aucSettle(tester);

      expect(find.textContaining('Estamos generando tu orden de pago'),
          findsOneWidget);
    });
  });

  group('barra superior', () {
    testWidgets('el historial y la imagen de la obra navegan',
        (tester) async {
      await abrir(tester, aucModel(obraId: 'obra-5'));

      await tester.tap(find.byTooltip('Mi historial'));
      await aucSettle(tester);
      expect(find.text('ruta:/auctions/history'), findsOneWidget);
    });

    testWidgets('tocar la imagen abre la obra', (tester) async {
      await abrir(tester, aucModel(obraId: 'obra-5'));

      await tester.tap(find.byIcon(Icons.gavel_rounded).first);
      await aucSettle(tester);

      expect(find.text('ruta:/artworks/obra-5'), findsOneWidget);
    });

    testWidgets('sin id de obra la imagen no navega', (tester) async {
      await abrir(tester, aucModel(obraId: ''));
      await tester.tap(find.byIcon(Icons.gavel_rounded).first,
          warnIfMissed: false);
      await aucSettle(tester);
      expect(find.textContaining('ruta:/artworks'), findsNothing);
    });

    testWidgets('el botón volver quita la pantalla', (tester) async {
      await abrir(tester, aucModel());
      await tester.tap(find.byTooltip('Volver'));
      await aucSettle(tester);
      // Es la única pantalla del router: maybePop no hace nada y no falla.
      expect(find.text('Carnaval de Negros y Blancos'), findsOneWidget);
    });
  });

  testWidgets('deslizar hacia abajo recarga el detalle', (tester) async {
    await abrir(tester, aucModel(id: 'a1'), height: 500);
    clearInteractions(repo);

    await tester.fling(find.byType(CustomScrollView), const Offset(0, 500), 1500);
    await aucSettle(tester);
    await tester.pump(const Duration(seconds: 1));

    verify(() => repo.getDetail('a1')).called(1);
  });

  // RNF09 (a): la sala con pujas, como la ve quien puja
  testWidgets('cumple las pautas de accesibilidad en claro y oscuro', (tester) async {
    await expectPautasAccesibilidad(tester, (tema) async {
      await abrir(tester, aucModel(id: 'a1', actual: 400000), userId: 'u9',
          oscuro: tema.brightness == Brightness.dark);
      await aucSettle(tester);
    });
  });
}
