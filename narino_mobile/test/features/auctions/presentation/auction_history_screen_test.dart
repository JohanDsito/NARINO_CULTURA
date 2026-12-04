import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/auctions/data/auctions_repository.dart';
import 'package:narino_cultura/features/auctions/domain/auction_model.dart';
import 'package:narino_cultura/features/auctions/presentation/providers/auctions_provider.dart';
import 'package:narino_cultura/features/auctions/presentation/screens/auction_history_screen.dart';
import 'package:narino_cultura/features/profile/data/profile_repository.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';

import '../support/auc_fake_profile_notifier.dart';
import '../support/auc_model_factory.dart';
import '../support/auc_profile_factory.dart';
import '../support/auc_pump_app.dart';

class _MockRepo extends Mock implements AuctionsRepository {}

class _MockProfileRepo extends Mock implements ProfileRepository {}

void main() {
  late _MockRepo repo;

  setUpAll(() => ApiClient.instance.init());
  setUp(() => repo = _MockRepo());

  List<Override> overrides() => [
        auctionsRepositoryProvider.overrideWithValue(repo),
        profileProvider
            .overrideWith((ref) => AucFakeProfileNotifier(aucProfile())),
      ];

  void stub({
    required bool participante,
    String? estado,
    required List<AuctionModel> list,
  }) =>
      when(() => repo.getAuctions(
            estado: estado,
            participating: participante,
            mine: !participante,
          )).thenAnswer((_) async => list);

  /// Toca un chip de estado, desplazando la fila horizontal si hace falta.
  Future<void> tocarChip(WidgetTester tester, String label) async {
    final fila = find.descendant(
        of: find.byType(ListView).first, matching: find.byType(Scrollable));
    await tester.drag(fila, const Offset(800, 0)); // vuelve al inicio
    await tester.pump();
    await tester.scrollUntilVisible(find.text(label), 80, scrollable: fila);
    await tester.ensureVisible(find.text(label));
    await tester.pump();
    await tester.tap(find.text(label));
    await aucSettle(tester);
  }

  testWidgets('"Mis pujas" muestra el resultado de cada subasta en que pujé',
      (tester) async {
    stub(participante: true, list: [
      aucModel(id: '1', titulo: 'Gané esta', estado: 'cerrada', ganadorId: 'u1'),
      aucModel(
          id: '2', titulo: 'Perdí esta', estado: 'cerrada', ganadorId: 'otro'),
      aucModel(id: '3', titulo: 'Voy primero', lider: 'u1', actual: 450000),
      aucModel(id: '4', titulo: 'Me superaron', lider: 'otro', actual: 450000),
      aucModel(id: '5', titulo: 'Anulada', estado: 'cancelada'),
    ]);
    stub(participante: false, list: []);

    await aucPumpApp(tester, const AuctionHistoryScreen(),
        overrides: overrides(), height: 4000);

    expect(find.text('Mi historial de subastas'), findsOneWidget);
    expect(find.text('Ganaste'), findsOneWidget);
    expect(find.text('No ganaste'), findsOneWidget);
    expect(find.text('Vas ganando'), findsOneWidget);
    expect(find.text('Te superaron'), findsOneWidget);
    // Cancelada: ningún resultado de puja, solo la fase.
    expect(find.text('CANCELADA'), findsOneWidget);
    expect(find.text(r'$450.000'), findsNWidgets(2));
  });

  testWidgets('"Mis subastas" lista las que abrí sin resultados de puja',
      (tester) async {
    stub(participante: true, list: []);
    stub(participante: false, list: [
      aucModel(id: '9', titulo: 'La mía', artistaId: 'u1', lider: 'u1'),
    ]);

    await aucPumpApp(tester, const AuctionHistoryScreen(),
        overrides: overrides());
    await tester.tap(find.text('Mis subastas'));
    await aucSettle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('La mía'), findsOneWidget);
    expect(find.text('Vas ganando'), findsNothing);
    expect(find.text('EN VIVO'), findsOneWidget);
  });

  testWidgets('estados vacíos de cada pestaña', (tester) async {
    stub(participante: true, list: []);
    stub(participante: false, list: []);

    await aucPumpApp(tester, const AuctionHistoryScreen(),
        overrides: overrides());
    expect(find.text('Aún no has pujado'), findsOneWidget);

    await tester.tap(find.text('Mis subastas'));
    await aucSettle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('No has abierto subastas'), findsOneWidget);
  });

  testWidgets('elegir un estado vuelve a pedir con ese filtro',
      (tester) async {
    stub(participante: true, list: []);
    stub(participante: true, estado: 'cerrada', list: [
      aucModel(id: '7', titulo: 'Finalizada vieja', estado: 'cerrada'),
    ]);
    stub(participante: false, list: []);

    await aucPumpApp(tester, const AuctionHistoryScreen(),
        overrides: overrides());
    await tocarChip(tester, 'Finalizadas');

    expect(find.text('Finalizada vieja'), findsOneWidget);
    verify(() => repo.getAuctions(
        estado: 'cerrada', participating: true, mine: false)).called(1);
  });

  testWidgets('los otros filtros también se pueden elegir', (tester) async {
    for (final e in ['activa', 'pendiente', 'cancelada']) {
      stub(participante: true, estado: e, list: []);
      stub(participante: false, estado: e, list: []);
    }
    stub(participante: true, list: []);
    stub(participante: false, list: []);
    await aucPumpApp(tester, const AuctionHistoryScreen(),
        overrides: overrides());

    for (final label in ['En curso', 'En revisión', 'Canceladas', 'Todas']) {
      await tocarChip(tester, label);
      expect(
          tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
              .selected,
          isTrue);
    }
  });

  testWidgets('error: mensaje y Reintentar vuelve a pedir', (tester) async {
    var n = 0;
    when(() => repo.getAuctions(
          estado: null,
          participating: true,
          mine: false,
        )).thenAnswer((_) async {
      n++;
      if (n == 1) throw 'Sin conexión';
      return [aucModel(titulo: 'Ahora sí')];
    });
    stub(participante: false, list: []);

    await aucPumpApp(tester, const AuctionHistoryScreen(),
        overrides: overrides());

    expect(find.text('No pudimos cargar el historial'), findsOneWidget);
    expect(find.text('Sin conexión'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await aucSettle(tester);

    expect(find.text('Ahora sí'), findsOneWidget);
  });

  testWidgets('tocar una fila abre el detalle y el refresco vuelve a pedir',
      (tester) async {
    stub(participante: true, list: [aucModel(id: 'zz', titulo: 'Detalle')]);
    stub(participante: false, list: []);
    await aucPumpApp(tester, const AuctionHistoryScreen(),
        overrides: overrides());

    await tester.fling(find.byType(ListView).last, const Offset(0, 400), 1000);
    await aucSettle(tester);
    await tester.pump(const Duration(seconds: 1));
    verify(() => repo.getAuctions(
        estado: null, participating: true, mine: false)).called(2);

    await tester.tap(find.text('Detalle'));
    await aucSettle(tester);
    expect(find.text('ruta:/auctions/zz'), findsOneWidget);
  });

  testWidgets('sin el perfil del usuario no se muestran resultados de puja',
      (tester) async {
    stub(participante: true, list: [
      aucModel(titulo: 'Sin saber quién soy', lider: 'u1'),
    ]);
    stub(participante: false, list: []);
    // Perfil cargado pero sin id de usuario.
    await aucPumpApp(tester, const AuctionHistoryScreen(), overrides: [
      auctionsRepositoryProvider.overrideWithValue(repo),
      profileProvider.overrideWith(
          (ref) => AucFakeProfileNotifier(aucProfile(userId: ''))),
    ]);

    // Con userId vacío el historial queda vacío (no se puede saber de quién es).
    expect(find.text('Aún no has pujado'), findsOneWidget);
    expect(find.text('Vas ganando'), findsNothing);
  });

  testWidgets(
      'si el perfil solo llegó por el repositorio, las filas no muestran '
      'resultado de puja', (tester) async {
    final profileRepo = _MockProfileRepo();
    when(profileRepo.getMyProfile).thenAnswer((_) async => aucProfile());
    stub(participante: true, list: [
      aucModel(titulo: 'Fila sin resultado', lider: 'u1'),
    ]);
    stub(participante: false, list: []);

    await aucPumpApp(tester, const AuctionHistoryScreen(), overrides: [
      auctionsRepositoryProvider.overrideWithValue(repo),
      profileRepositoryProvider.overrideWithValue(profileRepo),
      profileProvider.overrideWith((ref) => AucFakeProfileNotifier(null)),
    ]);

    expect(find.text('Fila sin resultado'), findsOneWidget);
    expect(find.text('Vas ganando'), findsNothing);
  });
}
