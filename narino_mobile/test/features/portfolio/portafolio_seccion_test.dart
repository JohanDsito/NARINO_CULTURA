import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/portfolio/presentation/providers/portfolio_provider.dart';
import 'package:narino_cultura/features/portfolio/presentation/widgets/portafolio_miniatura.dart';
import 'package:narino_cultura/features/portfolio/presentation/widgets/portafolio_seccion.dart';

import '../../support/cobd_canales.dart';
import '../../support/cobd_harness.dart';
import '../../support/cobd_portafolio.dart';
import '../../support/imagen_respaldo.dart';

void main() {
  late CobdRepoPortafolio repo;

  Future<CobdCanales> abrir(WidgetTester tester) async {
    cobdPantalla(tester, alto: 1400);
    final canales = CobdCanales(tester)..instalar();
    await tester.pumpWidget(cobdApp(
      Scaffold(body: ListView(children: const [Text('Obras'), PortafolioSeccion(slug: 'ana')])),
      overrides: [portfolioRepositoryProvider.overrideWithValue(repo)],
    ));
    await tester.pumpAndSettle();
    return canales;
  }

  setUp(() => repo = CobdRepoPortafolio());

  testWidgets('sin fotos ni videos no ocupa lugar', (tester) async {
    await abrir(tester);
    expect(find.text('Obras'), findsOneWidget);
    expect(find.text('Fotos y videos'), findsNothing);
  });

  testWidgets('muestra cada elemento con su título y su descripción', (tester) async {
    repo.publicos = [
      cobdElemento(),
      cobdElemento(id: 'p2', esVideo: true, titulo: 'Taller', descripcion: '', url: 'https://img.test/t.mp4'),
      cobdElemento(id: 'p3', titulo: 'Sin archivo', descripcion: '', url: ''),
    ];
    await abrir(tester);
    expect(find.text('Fotos y videos'), findsOneWidget);
    expect(find.text('Mural del Carnaval'), findsOneWidget);
    expect(find.text('Pasto, 2025'), findsOneWidget);
    expect(find.text('Taller'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_outline_rounded), findsOneWidget);
    // Una foto sin archivo muestra el respaldo
    expect(find.byIcon(Icons.image_outlined), findsWidgets);
    expect(find.byType(PortafolioMiniatura), findsNWidgets(3));
  });

  testWidgets('tocar un video lo abre; tocar una foto no abre nada', (tester) async {
    repo.publicos = [
      cobdElemento(),
      cobdElemento(id: 'p2', esVideo: true, titulo: 'Taller', url: 'https://img.test/t.mp4'),
    ];
    final canales = await abrir(tester);
    await tester.tap(find.text('Mural del Carnaval'));
    await tester.pumpAndSettle();
    expect(canales.abiertos, isEmpty);

    await tester.tap(find.text('Taller'));
    await tester.pumpAndSettle();
    expect(canales.abiertos, ['https://img.test/t.mp4']);
  });

  testWidgets('si el video no se puede abrir, o el enlace no es http(s), lo avisa', (tester) async {
    repo.publicos = [
      cobdElemento(id: 'p1', esVideo: true, titulo: 'Raro', url: 'intent://x'),
      cobdElemento(id: 'p2', esVideo: true, titulo: 'Caído', url: 'https://img.test/c.mp4'),
    ];
    final canales = await abrir(tester);
    await tester.tap(find.text('Raro'));
    await tester.pumpAndSettle();
    expect(find.text('No se pudo abrir el video.'), findsOneWidget);
    expect(canales.abiertos, isEmpty);

    canales.puedeAbrir = false;
    await tester.tap(find.text('Caído'));
    await tester.pumpAndSettle();
    expect(canales.abiertos, ['https://img.test/c.mp4']);
    expect(find.text('No se pudo abrir el video.'), findsOneWidget);
  });

  testWidgets('si la foto no carga, queda el respaldo con el ícono', (tester) async {
    repo.publicos = [cobdElemento()];
    await abrir(tester);
    final respaldos = RespaldosDeImagen(tester);
    await respaldos.mostrar(respaldos.error);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
  });
}
