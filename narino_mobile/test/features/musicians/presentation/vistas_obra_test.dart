import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/vistas_obra_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/musician_detail_screen.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/musician_detail_screen/musical_work_card.dart';

import '../../../support/cobd_canales.dart';
import '../../../support/cobd_harness.dart';
import '../../../support/cobd_musicos.dart';

void main() {
  late CobdRepoMusicos repo;

  setUp(() => repo = CobdRepoMusicos(detalle: cobdMusico()));

  group('ContadorVistasObra', () {
    ProviderContainer contenedor({String? miId = 'u-1'}) {
      final c = ProviderContainer(overrides: [
        musicianRepositoryProvider.overrideWithValue(repo),
        currentUserIdProvider.overrideWith((ref) async => miId),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('sin sesión no registra nada', () async {
      final c = contenedor(miId: null);
      await c.read(contadorVistasObraProvider).contar('w1');
      expect(repo.vistas, isEmpty);
    });

    test('si no se puede leer la sesión no registra nada ni lanza', () async {
      final c = ProviderContainer(overrides: [
        musicianRepositoryProvider.overrideWithValue(repo),
        currentUserIdProvider.overrideWith((ref) async => throw 'sin almacenamiento'),
      ]);
      addTearDown(c.dispose);
      await c.read(contadorVistasObraProvider).contar('w1');
      expect(repo.vistas, isEmpty);
    });

    test('cuenta una sola vez cada obra mientras la app está abierta', () async {
      final contador = contenedor().read(contadorVistasObraProvider);
      await contador.contar('w1');
      await contador.contar('w1');
      await contador.contar('w2');
      expect(repo.vistas, ['w1', 'w2']);
    });

    test('dos aperturas seguidas de la misma obra cuentan una vista', () async {
      final contador = contenedor().read(contadorVistasObraProvider);
      await Future.wait([contador.contar('w1'), contador.contar('w1')]);
      expect(repo.vistas, ['w1']);
    });

    test('si el servidor falla no avisa y la próxima apertura lo reintenta',
        () async {
      final contador = contenedor().read(contadorVistasObraProvider);
      repo.errorVista = 'Sin conexión.';
      await contador.contar('w1');

      repo.errorVista = null;
      await contador.contar('w1');
      await contador.contar('w1');
      expect(repo.vistas, ['w1', 'w1']);
    });
  });

  group('al abrir el enlace de una obra', () {
    Future<CobdCanales> abrir(WidgetTester tester, {String? miId = 'u-1'}) async {
      repo.obras = [cobdObra(id: 'w1', title: 'Canción 1', youtube: 'https://youtu.be/x')];
      cobdPantalla(tester, alto: 1800);
      final canales = CobdCanales(tester)..instalar();
      await tester.pumpWidget(cobdApp(
        const MusicianDetailScreen(slug: 'los-andinos'),
        overrides: [
          musicianRepositoryProvider.overrideWithValue(repo),
          currentUserRoleProvider.overrideWith((ref) async => 'comprador'),
          currentUserIdProvider.overrideWith((ref) async => miId),
        ],
      ));
      await tester.pumpAndSettle();
      return canales;
    }

    testWidgets('lo abre y registra la vista de la obra', (tester) async {
      final canales = await abrir(tester);
      await tester.tap(find.text('YouTube'));
      await tester.pumpAndSettle();

      expect(canales.abiertos, ['https://youtu.be/x']);
      expect(repo.vistas, ['w1']);
    });

    testWidgets('sin sesión lo abre igual, pero no registra la vista',
        (tester) async {
      final canales = await abrir(tester, miId: null);
      await tester.tap(find.text('YouTube'));
      await tester.pumpAndSettle();

      expect(canales.abiertos, ['https://youtu.be/x']);
      expect(repo.vistas, isEmpty);
    });
  });

  testWidgets('la tarjeta sin onAbrir abre el enlace sin fallar', (tester) async {
    final canales = CobdCanales(tester)..instalar();
    await tester.pumpWidget(cobdApp(Scaffold(
      body: MusicalWorkCard(obra: cobdObra(spotify: 'https://open.spotify.com/t')),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spotify'));
    await tester.pumpAndSettle();

    expect(canales.abiertos, ['https://open.spotify.com/t']);
  });
}
