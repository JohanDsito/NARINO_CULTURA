import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/auctions/data/auctions_repository.dart';
import 'package:narino_cultura/features/auctions/domain/auction_model.dart';
import 'package:narino_cultura/features/auctions/presentation/providers/auctions_provider.dart';
import 'package:narino_cultura/features/auctions/presentation/screens/auction_detail_screen.dart';
import 'package:narino_cultura/features/auctions/presentation/screens/create_auction_screen.dart';

import '../support/auc_fake_ws_client.dart';
import '../support/auc_model_factory.dart';
import '../support/auc_pump_app.dart';

class _MockRepo extends Mock implements AuctionsRepository {}

void main() {
  late _MockRepo repo;
  late AucFakeWsClient ws;

  setUpAll(() => registerFallbackValue(DateTime(2026)));

  setUp(() {
    repo = _MockRepo();
    ws = AucFakeWsClient();
    when(() => repo.getAuctions(estado: any(named: 'estado')))
        .thenAnswer((_) async => []);
  });

  group('detalle: acciones del vendedor mientras está en revisión', () {
    Future<void> abrir(WidgetTester tester, AuctionModel a,
        {String? userId = 'yo'}) async {
      when(() => repo.getDetail(a.id)).thenAnswer((_) async => a);
      await aucPumpApp(
        tester,
        AuctionDetailScreen(auctionId: a.id, ws: ws),
        height: 2400,
        overrides: [
          auctionsRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWith((ref) async => userId),
        ],
      );
    }

    testWidgets('el vendedor de una subasta pendiente puede editar o cancelar',
        (tester) async {
      await abrir(tester, aucModel(estado: 'pendiente', artistaId: 'yo'));
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Cancelar subasta'), findsOneWidget);
    });

    testWidgets('quien no es el vendedor, o una subasta ya aprobada, no las ofrece',
        (tester) async {
      await abrir(tester, aucModel(estado: 'pendiente', artistaId: 'otro'));
      expect(find.text('Cancelar subasta'), findsNothing);

      await abrir(tester, aucModel(estado: 'activa', artistaId: 'yo'));
      expect(find.text('Cancelar subasta'), findsNothing);
      expect(find.text('Editar'), findsNothing);
    });

    testWidgets('Editar abre la edición y al volver recarga la subasta',
        (tester) async {
      await abrir(tester, aucModel(estado: 'pendiente', artistaId: 'yo'));
      await tester.tap(find.text('Editar'));
      await aucSettle(tester);
      expect(find.text('ruta:/auctions/a1/edit'), findsOneWidget);

      verify(() => repo.getDetail('a1')).called(1);
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pop();
      await aucSettle(tester);
      // mocktail no vuelve a contar las llamadas ya verificadas: la recarga es 1 más.
      verify(() => repo.getDetail('a1')).called(1);
    });

    testWidgets('al volver de editar se refresca "Mis subastas"', (tester) async {
      var cargas = 0;
      final a = aucModel(estado: 'pendiente', artistaId: 'yo');
      when(() => repo.getDetail(a.id)).thenAnswer((_) async => a);
      await aucPumpApp(
        tester,
        AuctionDetailScreen(auctionId: a.id, ws: ws),
        height: 2400,
        overrides: [
          auctionsRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWith((ref) async => 'yo'),
          auctionHistoryProvider.overrideWith((ref, params) async {
            cargas++;
            return <AuctionModel>[];
          }),
        ],
      );
      final contenedor = ProviderScope.containerOf(
          tester.element(find.byType(AuctionDetailScreen)));
      const params = AuctionHistoryParams(mode: 'artista');
      contenedor.listen(auctionHistoryProvider(params), (_, __) {});
      await contenedor.read(auctionHistoryProvider(params).future);
      expect(cargas, 1);

      await tester.tap(find.text('Editar'));
      await aucSettle(tester);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await aucSettle(tester);
      await contenedor.read(auctionHistoryProvider(params).future);

      expect(cargas, 2);
    });

    testWidgets('Cancelar pide confirmación, cancela y vuelve a la lista',
        (tester) async {
      when(() => repo.cancelAuction('a1')).thenAnswer((_) async {});
      await abrir(tester, aucModel(estado: 'pendiente', artistaId: 'yo'));

      await tester.tap(find.text('Cancelar subasta'));
      await aucSettle(tester);
      expect(find.text('¿Cancelar esta subasta?'), findsOneWidget);
      await tester.tap(find.text('Sí, cancelar'));
      await aucSettle(tester);

      verify(() => repo.cancelAuction('a1')).called(1);
      expect(find.text('ruta:/auctions'), findsOneWidget);
    });

    testWidgets('si se sale mientras se cancela, no pasa nada más', (tester) async {
      when(() => repo.cancelAuction('a1')).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      final sub = aucModel(estado: 'pendiente', artistaId: 'yo');
      when(() => repo.getDetail(sub.id)).thenAnswer((_) async => sub);
      await aucPumpApp(
        tester,
        AuctionDetailScreen(auctionId: sub.id, ws: ws),
        pushed: true,
        height: 2400,
        overrides: [
          auctionsRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWith((ref) async => 'yo'),
        ],
      );

      await tester.tap(find.text('Cancelar subasta'));
      await aucSettle(tester);
      await tester.tap(find.text('Sí, cancelar'));
      await tester.pump();
      GoRouter.of(tester.element(find.byType(AuctionDetailScreen))).pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(AuctionDetailScreen), findsNothing);
      await tester.pump(const Duration(seconds: 3));

      expect(tester.takeException(), isNull);
      expect(find.text('ruta:/auctions'), findsNothing);
    });

    testWidgets('si la persona se arrepiente no se cancela nada', (tester) async {
      await abrir(tester, aucModel(estado: 'pendiente', artistaId: 'yo'));
      await tester.tap(find.text('Cancelar subasta'));
      await aucSettle(tester);
      await tester.tap(find.text('Mantenerla'));
      await aucSettle(tester);

      verifyNever(() => repo.cancelAuction(any()));
      expect(find.text('Cancelar subasta'), findsOneWidget);
    });

    testWidgets('si el servidor no deja cancelar, avisa y se puede reintentar',
        (tester) async {
      when(() => repo.cancelAuction('a1'))
          .thenThrow('Solo se pueden modificar o eliminar subastas en estado PENDIENTE.');
      await abrir(tester, aucModel(estado: 'pendiente', artistaId: 'yo'));

      await tester.tap(find.text('Cancelar subasta'));
      await aucSettle(tester);
      await tester.tap(find.text('Sí, cancelar'));
      await aucSettle(tester);

      expect(find.text('Solo se pueden modificar o eliminar subastas en estado PENDIENTE.'),
          findsOneWidget);
      expect(find.text('Cancelar subasta'), findsOneWidget);
    });
  });

  group('pantalla de edición', () {
    Future<void> abrir(WidgetTester tester, AuctionModel a) =>
        aucPumpApp(
          tester,
          CreateAuctionScreen(subasta: a),
          pushed: true,
          height: 1800,
          width: 430,
          overrides: [auctionsRepositoryProvider.overrideWithValue(repo)],
        );

    AuctionModel pendiente({Duration cierre = const Duration(days: 6)}) =>
        aucModel(
            estado: 'pendiente',
            base: 400000,
            inicio: const Duration(days: 1),
            cierre: const Duration(days: 1) + cierre);

    void stubActualizar() => when(() => repo.updateAuction(
          id: any(named: 'id'),
          precioBase: any(named: 'precioBase'),
          fechaInicio: any(named: 'fechaInicio'),
          fechaFin: any(named: 'fechaFin'),
        )).thenAnswer((_) async => aucModel(estado: 'pendiente'));

    Future<void> guardar(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Guardar cambios'));
      await tester.tap(find.text('Guardar cambios'));
      await aucSettle(tester);
    }

    testWidgets('trae el precio, la obra y la duración actual de la subasta',
        (tester) async {
      await abrir(tester, pendiente());
      expect(find.text('Editar subasta'), findsOneWidget);
      expect(find.text('Obra de la subasta'), findsOneWidget);
      expect(find.text('Carnaval de Negros y Blancos'), findsOneWidget);
      expect(find.text('¿Qué obra vas a subastar?'), findsNothing);
      expect(find.widgetWithText(TextField, '400000'), findsOneWidget);
      expect(find.textContaining('Duración actual: 6 días'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsOneWidget);
    });

    testWidgets('editar solo el precio manda solo el precio, sin fechas',
        (tester) async {
      stubActualizar();
      await abrir(tester, pendiente());
      await tester.enterText(find.widgetWithText(TextField, '400000'), '450000');
      await guardar(tester);

      verify(() => repo.updateAuction(
            id: 'a1',
            precioBase: 450000,
            fechaInicio: null,
            fechaFin: null,
          )).called(1);
      expect(find.text('Guardamos los cambios de tu subasta.'), findsOneWidget);
      expect(find.text('inicio'), findsOneWidget);
    });

    for (final (horas, texto) in [(36, '36 h'), (12, '12 h')]) {
      testWidgets('una subasta de $texto conserva su duración al editar',
          (tester) async {
        stubActualizar();
        await abrir(tester, pendiente(cierre: Duration(hours: horas)));
        expect(find.textContaining('Duración actual: $texto'), findsOneWidget);
        await guardar(tester);

        verify(() => repo.updateAuction(
              id: 'a1',
              precioBase: 400000,
              fechaInicio: null,
              fechaFin: null,
            )).called(1);
      });
    }

    testWidgets('un día exacto se muestra como 1 día', (tester) async {
      await abrir(tester, pendiente(cierre: const Duration(days: 1)));
      expect(find.textContaining('Duración actual: 1 día.'), findsOneWidget);
    });

    testWidgets('cambiar la duración manda un fin calculado y no el inicio',
        (tester) async {
      stubActualizar();
      final a = pendiente();
      await abrir(tester, a);
      await tester.tap(find.text('14 días'));
      await tester.pump();
      expect(find.textContaining('Duración actual'), findsNothing);
      await guardar(tester);

      final c = verify(() => repo.updateAuction(
            id: 'a1',
            precioBase: 400000,
            fechaInicio: null,
            fechaFin: captureAny(named: 'fechaFin'),
          ))
        ..called(1);
      final fin = c.captured.single as DateTime;
      expect(fin.difference(a.fechaInicio), const Duration(days: 14));
    });

    testWidgets('cambiar el inicio mueve el fin con la misma duración',
        (tester) async {
      stubActualizar();
      final a = pendiente(cierre: const Duration(hours: 36));
      await abrir(tester, a);

      // Mes siguiente: ahí todos los días se pueden elegir.
      await tester.tap(find.textContaining('Empieza:'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await guardar(tester);

      final c = verify(() => repo.updateAuction(
            id: 'a1',
            precioBase: 400000,
            fechaInicio: captureAny(named: 'fechaInicio'),
            fechaFin: captureAny(named: 'fechaFin'),
          ))
        ..called(1);
      final inicio = c.captured[0] as DateTime;
      final fin = c.captured[1] as DateTime;
      expect(inicio.day, 15);
      expect(fin.difference(inicio), const Duration(hours: 36));
    });

    testWidgets('sin precio pide escribirlo, pero no pide elegir obra',
        (tester) async {
      await abrir(tester, pendiente());
      await tester.enterText(find.widgetWithText(TextField, '400000'), '');
      await guardar(tester);

      expect(find.text('Para continuar, escribe un precio base.'),
          findsOneWidget);
      verifyNever(() => repo.updateAuction(
            id: any(named: 'id'),
            precioBase: any(named: 'precioBase'),
            fechaInicio: any(named: 'fechaInicio'),
            fechaFin: any(named: 'fechaFin'),
          ));
    });

    testWidgets('si el servidor la rechaza muestra el motivo', (tester) async {
      when(() => repo.updateAuction(
            id: any(named: 'id'),
            precioBase: any(named: 'precioBase'),
            fechaInicio: any(named: 'fechaInicio'),
            fechaFin: any(named: 'fechaFin'),
          )).thenThrow(
          'Solo se pueden modificar o eliminar subastas en estado PENDIENTE.');
      await abrir(tester, pendiente());
      await guardar(tester);

      expect(
          find.text(
              'Solo se pueden modificar o eliminar subastas en estado PENDIENTE.'),
          findsOneWidget);
    });

    testWidgets('si se sale mientras guarda, no pasa nada', (tester) async {
      final a = pendiente();
      when(() => repo.updateAuction(
            id: any(named: 'id'),
            precioBase: any(named: 'precioBase'),
            fechaInicio: any(named: 'fechaInicio'),
            fechaFin: any(named: 'fechaFin'),
          )).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(seconds: 2));
        return aucModel(estado: 'pendiente');
      });
      await abrir(tester, a);
      await tester.ensureVisible(find.text('Guardar cambios'));
      await tester.tap(find.text('Guardar cambios'));
      await tester.pump();
      GoRouter.of(tester.element(find.byType(CreateAuctionScreen))).pop();
      // Primero termina la salida de la pantalla; después llega la respuesta.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CreateAuctionScreen), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull);
      expect(find.text('Guardamos los cambios de tu subasta.'), findsNothing);
    });
  });
}
