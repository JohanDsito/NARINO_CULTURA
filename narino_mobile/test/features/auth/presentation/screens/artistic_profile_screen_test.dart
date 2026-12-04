import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/auth/presentation/screens/artistic_profile_screen.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';

import '../../../../support/cobd_harness.dart';
import '../../../../support/cobd_musicos.dart';
import '../../../../support/cobd_repo_perfil.dart';

void main() {
  late CobdRepoPerfil perfil;
  late CobdRepoMusicos musicos;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    perfil = CobdRepoPerfil();
    musicos = CobdRepoMusicos(generos: const [
      MusicGenreModel(id: 1, name: 'Rock', slug: 'rock'),
      MusicGenreModel(id: 2, name: 'Andina', slug: 'andina'),
    ]);
  });

  Future<void> abrir(WidgetTester tester) async {
    cobdPantalla(tester, alto: 2400);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(cobdApp(
      ArtisticProfileScreen(profileRepo: perfil, musicianRepo: musicos),
      destinos: ['/home'],
    ));
    await cobdAsentar(tester);
  }

  ProfileModel conDisciplina(String d, {String nombre = 'Ana'}) =>
      ProfileModel.fromJson({'discipline': d, 'artistic_name': nombre});

  testWidgets('sin perfil previo ofrece elegir la disciplina', (tester) async {
    await abrir(tester);
    expect(find.text('¿Qué creas, Artista?'), findsOneWidget);
    for (final d in [
      'Artesanía',
      'Fotografía',
      'Escultura',
      'Pintura',
      'Música'
    ]) {
      expect(find.text(d), findsOneWidget, reason: d);
    }
    expect(
        tester
            .widget<ElevatedButton>(find.byType(ElevatedButton).first)
            .onPressed,
        isNull);
  });

  testWidgets('si no puede leer el perfil igual muestra la elección',
      (tester) async {
    perfil.errorLeer = 'sin red';
    await abrir(tester);
    expect(find.text('Continuar'), findsOneWidget);
  });

  testWidgets('un perfil sin disciplina saluda con su nombre artístico',
      (tester) async {
    perfil.perfil = conDisciplina('', nombre: 'Ana');
    await abrir(tester);
    expect(find.text('¿Qué creas, Ana?'), findsOneWidget);
  });

  testWidgets('con una disciplina no musical ya guardada va al inicio',
      (tester) async {
    perfil.perfil = conDisciplina('Pintor');
    await abrir(tester);
    expect(find.text('DESTINO /home'), findsOneWidget);
  });

  testWidgets('con música guardada y perfil musical existente va al inicio',
      (tester) async {
    perfil.perfil = conDisciplina('Música');
    musicos.miPerfil = cobdMusico();
    await abrir(tester);
    expect(find.text('DESTINO /home'), findsOneWidget);
  });

  testWidgets('con música guardada pero sin perfil musical pasa al paso 2',
      (tester) async {
    perfil.perfil = conDisciplina('Música', nombre: 'Ana Sol');
    await abrir(tester);
    expect(find.text('Tu perfil musical'), findsOneWidget);
    expect(find.text('Rock'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Ana Sol'), findsOneWidget);
    // Venía de una sesión anterior: no hay botón de volver al paso 1.
    expect(find.byTooltip('Volver'), findsNothing);
  });

  testWidgets('si se sale mientras busca el perfil musical, no pasa nada',
      (tester) async {
    final puerta = Completer<void>();
    musicos.puertaMiPerfil = puerta.future;
    perfil.perfil = conDisciplina('Música');
    await abrir(tester);

    await tester.pumpWidget(const SizedBox());
    puerta.complete();
    await cobdAsentar(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('si se sale mientras guarda la disciplina, no pasa nada',
      (tester) async {
    final puerta = Completer<void>();
    perfil.puertaGuardar = puerta.future;
    await abrir(tester);
    await tester.tap(find.text('Pintura'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    puerta.complete();
    await cobdAsentar(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('elegir una disciplina no musical la guarda y va al inicio',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Pintura'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await cobdAsentar(tester);

    expect(perfil.disciplinasGuardadas, ['Pintor']);
    expect(find.text('DESTINO /home'), findsOneWidget);
  });

  testWidgets('si no se puede guardar la disciplina lo avisa', (tester) async {
    perfil.errorGuardar = 'falló';
    await abrir(tester);
    await tester.tap(find.text('Escultura'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await cobdAsentar(tester);
    expect(find.text('No se pudo guardar tu disciplina. Intenta de nuevo.'),
        findsOneWidget);
    expect(find.text('DESTINO /home'), findsNothing);
  });

  testWidgets('"Completar más tarde" va al inicio', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Completar más tarde'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /home'), findsOneWidget);
  });

  group('paso de músico', () {
    Future<void> irAMusica(WidgetTester tester) async {
      await abrir(tester);
      await tester.tap(find.text('Música'));
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await cobdAsentar(tester);
    }

    testWidgets('elegir Música lleva al paso 2 y se puede volver',
        (tester) async {
      await irAMusica(tester);
      expect(perfil.disciplinasGuardadas, ['Música']);
      expect(find.text('Tu perfil musical'), findsOneWidget);
      expect(find.text('Rock'), findsOneWidget);

      await tester.tap(find.byTooltip('Volver'));
      await cobdAsentar(tester);
      expect(find.text('Continuar'), findsOneWidget);
    });

    testWidgets('sin nombre artístico no se puede finalizar', (tester) async {
      await irAMusica(tester);
      await tester.enterText(find.byType(TextFormField), '');
      await tester.tap(find.text('Finalizar'));
      await tester.pump();
      expect(find.text('Escribe tu nombre artístico'), findsOneWidget);
      expect(musicos.perfilesGuardados, isEmpty);

      // Escribir quita el aviso.
      await tester.enterText(find.byType(TextFormField), 'Nuevo');
      await tester.pump();
      expect(find.text('Escribe tu nombre artístico'), findsNothing);
    });

    testWidgets('guarda nombre, formato y géneros y va al inicio',
        (tester) async {
      await irAMusica(tester);
      await tester.enterText(find.byType(TextFormField), '  Los Andinos ');
      await tester.tap(find.text('Banda'));
      await tester.pump();
      await tester.tap(find.text('Rock'));
      await tester.tap(find.text('Andina'));
      await tester.pump();
      // Quitar y volver a poner un género.
      await tester.tap(find.text('Rock'));
      await tester.pump();
      await tester.tap(find.text('Finalizar'));
      await cobdAsentar(tester);

      expect(musicos.perfilesGuardados.single, {
        'nombre': 'Los Andinos',
        'agrupacion': 'BANDA',
        'generos': [2],
        'slug': null,
      });
      expect(find.text('DESTINO /home'), findsOneWidget);
    });

    testWidgets('el formato se puede deseleccionar', (tester) async {
      await irAMusica(tester);
      await tester.enterText(find.byType(TextFormField), 'Ana');
      await tester.tap(find.text('Dúo'));
      await tester.pump();
      await tester.tap(find.text('Dúo'));
      await tester.pump();
      await tester.tap(find.text('Finalizar'));
      await cobdAsentar(tester);
      expect(musicos.perfilesGuardados.single['agrupacion'], isNull);
    });

    testWidgets('si ya tenía perfil lo actualiza con su slug', (tester) async {
      musicos.miPerfil = null;
      await irAMusica(tester);
      musicos.miPerfil = cobdMusico(slug: 'ana');
      await tester.enterText(find.byType(TextFormField), 'Ana');
      await tester.tap(find.text('Finalizar'));
      await cobdAsentar(tester);
      expect(musicos.perfilesGuardados.single['slug'], 'ana');
    });

    testWidgets('si falla el guardado muestra el error', (tester) async {
      await irAMusica(tester);
      musicos.errorGuardarPerfil = 'No se pudo guardar.';
      await tester.enterText(find.byType(TextFormField), 'Ana');
      await tester.tap(find.text('Finalizar'));
      await cobdAsentar(tester);
      expect(find.text('No se pudo guardar.'), findsOneWidget);
      expect(find.text('DESTINO /home'), findsNothing);
    });

    testWidgets('mientras cargan los géneros muestra un indicador',
        (tester) async {
      final puerta = Completer<void>();
      musicos.puertaGeneros = puerta.future;
      await irAMusica(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      puerta.complete();
      await cobdAsentar(tester);
      expect(find.text('Rock'), findsOneWidget);
    });

    testWidgets('sin géneros cargados lo explica', (tester) async {
      musicos.errorGeneros = 'sin red';
      await irAMusica(tester);
      expect(
          find.textContaining('No pudimos cargar los géneros'), findsOneWidget);
    });

    testWidgets('"Completar más tarde" también sale del paso 2',
        (tester) async {
      await irAMusica(tester);
      await tester.tap(find.text('Completar más tarde'));
      await cobdAsentar(tester);
      expect(find.text('DESTINO /home'), findsOneWidget);
    });
  });
}
