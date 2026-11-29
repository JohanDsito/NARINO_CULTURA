import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/profile/domain/portfolio_item_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/portfolio_screen.dart';

import '../../../../support/imagen_respaldo.dart';
import '../../../../support/profile_fake_image_picker.dart';
import '../../../../support/profile_fake_notifier.dart';
import '../../../../support/profile_mock_repository.dart';
import '../../../../support/profile_pump.dart';

PortfolioItemModel _item(String id, String tipo, int orden) =>
    PortfolioItemModel(id: id, tipo: tipo, url: 'http://x/$id', orden: orden);

const _perfil = ProfileModel(
  id: 'ana',
  userId: 'u1',
  nombreArtistico: 'Ana',
  disciplina: 'Pintura',
  seguidores: 0,
  siguiendo: 0,
  esSeguido: false,
  esVerificado: true,
  redesSociales: {},
  totalObras: 0,
  obrasDisponibles: 0,
);

void main() {
  late ProfileMockRepository repo;
  late Directory tmp;
  late String imagen;
  late String video;
  late String enorme;

  setUpAll(() {
    registerFallbackValue(File('x'));
    tmp = Directory.systemTemp.createTempSync('portfolio_test');
    imagen = '${tmp.path}${Platform.pathSeparator}foto.png';
    File(imagen).writeAsBytesSync([1, 2, 3]);
    video = '${tmp.path}${Platform.pathSeparator}video.mp4';
    File(video).writeAsBytesSync([1, 2, 3, 4]);
    // 51 MB sin escribir los bytes: un archivo disperso.
    enorme = '${tmp.path}${Platform.pathSeparator}enorme.mp4';
    final raf = File(enorme).openSync(mode: FileMode.write);
    raf.truncateSync(51 * 1024 * 1024);
    raf.closeSync();
  });

  tearDownAll(() => tmp.deleteSync(recursive: true));

  setUp(() {
    repo = ProfileMockRepository();
    when(() => repo.addPortfolioItem(
          profileId: any(named: 'profileId'),
          file: any(named: 'file'),
          tipo: any(named: 'tipo'),
          titulo: any(named: 'titulo'),
          descripcion: any(named: 'descripcion'),
        )).thenAnswer((_) async => _item('nuevo', 'imagen', 99));
    when(() => repo.deletePortfolioItem(any(), any()))
        .thenAnswer((_) async {});
  });

  Future<void> abrir(WidgetTester tester,
      {List<PortfolioItemModel> items = const [], bool settle = true}) async {
    await pumpProfileRouted(
      tester,
      const PortfolioScreen(),
      overrides: [
        myProfileProvider.overrideWith(
            (_) => profileFakeNotifier(repo, profile: _perfil, portfolio: items)),
      ],
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Deja correr la E/S real (tamaño del archivo) y asienta la pantalla.
  Future<void> esperarIO(WidgetTester tester) async {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    // Sin pumpAndSettle: una imagen de red en carga anima sin parar.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('vacío: invita a agregar y muestra 0/30', (tester) async {
    await abrir(tester);

    expect(find.text('Mi portafolio (0/30)'), findsOneWidget);
    expect(find.text('Tu portafolio está vacío'), findsOneWidget);
    expect(find.text('Agregar elemento'), findsOneWidget);
  });

  testWidgets('con elementos los muestra en cuadrícula con su tipo',
      (tester) async {
    await abrir(tester, items: [
      _item('v1', 'video', 0),
      _item('i1', 'imagen', 1),
    ], settle: false);

    expect(find.text('Mi portafolio (2/30)'), findsOneWidget);
    expect(find.text('Tu portafolio está vacío'), findsNothing);
    expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
    expect(find.byIcon(Icons.videocam), findsOneWidget);
    expect(find.byIcon(Icons.image), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('una imagen del portafolio que no carga muestra un ícono de '
      'imagen', (tester) async {
    await abrir(tester, items: [_item('i1', 'imagen', 0)], settle: false);
    final r = RespaldosDeImagen(tester);
    final fallida = r.error;

    await r.mostrar(fallida);

    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('borrar un elemento lo quita de la lista', (tester) async {
    await abrir(tester, items: [_item('v1', 'video', 0), _item('v2', 'video', 1)]);

    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    verify(() => repo.deletePortfolioItem('ana', 'v1')).called(1);
    expect(find.text('Mi portafolio (1/30)'), findsOneWidget);
  });

  testWidgets('si falla el borrado avisa "Error al eliminar"', (tester) async {
    when(() => repo.deletePortfolioItem(any(), any())).thenThrow('Falló');
    await abrir(tester, items: [_item('v1', 'video', 0)]);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(find.text('Error al eliminar'), findsOneWidget);
    expect(find.text('Mi portafolio (1/30)'), findsOneWidget);
  });

  group('agregar', () {
    testWidgets('con 30 elementos avisa del máximo y no abre opciones',
        (tester) async {
      await abrir(tester, items: [
        for (var i = 0; i < 30; i++) _item('v$i', 'video', i),
      ]);

      await tester.tap(find.byIcon(Icons.add_circle_outline));
      await tester.pumpAndSettle();

      expect(find.text('Máximo 30 elementos en el portafolio.'),
          findsOneWidget);
      expect(find.text('Agregar imagen'), findsNothing);
    });

    testWidgets('cerrar la hoja sin elegir no hace nada', (tester) async {
      final llamadas = installProfileFakeImagePicker(imagePath: imagen);
      await abrir(tester);

      await tester.tap(find.byIcon(Icons.add_circle_outline));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(llamadas, isEmpty);
    });

    testWidgets('una imagen elegida se sube con tipo "imagen"',
        (tester) async {
      final llamadas = installProfileFakeImagePicker(imagePath: imagen);
      await abrir(tester);

      await tester.tap(find.text('Agregar elemento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agregar imagen'));
      await esperarIO(tester);

      expect(llamadas.single.method, 'pickImage');
      final f = verify(() => repo.addPortfolioItem(
            profileId: 'ana',
            file: captureAny(named: 'file'),
            tipo: 'imagen',
            titulo: null,
            descripcion: null,
          )).captured.single as File;
      expect(f.path, imagen);
      expect(find.text('Mi portafolio (1/30)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un video elegido se sube con tipo "video"', (tester) async {
      final llamadas = installProfileFakeImagePicker(videoPath: video);
      await abrir(tester);

      await tester.tap(find.byIcon(Icons.add_circle_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agregar video'));
      await esperarIO(tester);

      expect(llamadas.single.method, 'pickVideo');
      verify(() => repo.addPortfolioItem(
            profileId: 'ana',
            file: any(named: 'file'),
            tipo: 'video',
            titulo: null,
            descripcion: null,
          )).called(1);
    });

    testWidgets('si se cancela el selector no se sube nada', (tester) async {
      installProfileFakeImagePicker(imagePath: null);
      await abrir(tester);

      await tester.tap(find.byIcon(Icons.add_circle_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agregar imagen'));
      await esperarIO(tester);

      verifyNever(() => repo.addPortfolioItem(
            profileId: any(named: 'profileId'),
            file: any(named: 'file'),
            tipo: any(named: 'tipo'),
            titulo: any(named: 'titulo'),
            descripcion: any(named: 'descripcion'),
          ));
    });

    testWidgets('un archivo de más de 50 MB se rechaza', (tester) async {
      installProfileFakeImagePicker(videoPath: enorme);
      await abrir(tester);

      await tester.tap(find.byIcon(Icons.add_circle_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agregar video'));
      await esperarIO(tester);

      expect(find.text('El archivo supera los 50 MB permitidos.'),
          findsOneWidget);
      verifyNever(() => repo.addPortfolioItem(
            profileId: any(named: 'profileId'),
            file: any(named: 'file'),
            tipo: any(named: 'tipo'),
            titulo: any(named: 'titulo'),
            descripcion: any(named: 'descripcion'),
          ));
    });
  });
}
