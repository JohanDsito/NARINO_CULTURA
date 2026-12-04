// Las pantallas se construyen sin `const` a propósito: así la línea del constructor queda ejecutada (cobertura).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/shipping/domain/direccion_model.dart';
import 'package:narino_cultura/features/shipping/presentation/screens/direccion_form_screen.dart';
import 'package:narino_cultura/features/shipping/presentation/screens/mis_direcciones_screen.dart';

import 'shipping_data_test.dart' show direccionJson;
import 'support/repo_falso.dart';

void main() {
  late RepoFalso repo;
  setUp(() => repo = RepoFalso());

  group('Mis direcciones', () {
    testWidgets('lista las direcciones con la principal marcada y lleva a agregar una', (tester) async {
      repo.direcciones = [
        DireccionModel.fromJson(direccionJson),
        DireccionModel.fromJson({...direccionJson, 'id': 'd2', 'is_default': false, 'instructions': ''}),
      ];
      await montar(tester, MisDireccionesScreen(key: UniqueKey()), overrides: conRepo(repo));
      expect(find.text('Mis direcciones'), findsOneWidget);
      expect(find.text('Carlos Díaz · 3001234567'), findsNWidgets(2));
      expect(find.text('Calle 18 # 25-30, Centro · Pasto, Nariño'), findsNWidgets(2));
      expect(find.text('Principal'), findsOneWidget);
      expect(find.text('Timbre 2'), findsOneWidget);
      // Solo la que no es principal ofrece serlo
      expect(find.text('Hacerla principal'), findsOneWidget);
      await tester.tap(find.text('Agregar dirección'));
      await asentar(tester);
      expect(find.text('formulario:nueva'), findsOneWidget);
    });

    testWidgets('sin direcciones lo dice', (tester) async {
      repo.direcciones = [];
      await montar(tester, MisDireccionesScreen(key: UniqueKey()), overrides: conRepo(repo));
      expect(find.text('Todavía no guardas ninguna dirección.'), findsOneWidget);
    });

    testWidgets('editar lleva al formulario con la dirección; hacerla principal la recarga', (tester) async {
      repo.direcciones = [
        DireccionModel.fromJson({...direccionJson, 'id': 'd2', 'is_default': false}),
      ];
      await montar(tester, MisDireccionesScreen(key: UniqueKey()), overrides: conRepo(repo));
      await tester.tap(find.text('Hacerla principal'));
      await asentar(tester);
      expect(repo.principales, ['d2']);
      await tester.tap(find.text('Editar'));
      await asentar(tester);
      expect(find.text('formulario:d2'), findsOneWidget);
    });

    testWidgets('borrar pide confirmación; si el servidor rechaza, lo dice y deja reintentar', (tester) async {
      await montar(tester, MisDireccionesScreen(key: UniqueKey()), overrides: conRepo(repo));
      await tester.tap(find.text('Borrar'));
      await asentar(tester);
      expect(find.text('¿Borrar esta dirección?'), findsOneWidget);
      expect(find.text('Las compras que ya hiciste a esta dirección no cambian.'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await asentar(tester);
      expect(repo.borradas, isEmpty);

      repo.errorAccion = 'No encontramos lo que buscabas.';
      await tester.tap(find.text('Borrar'));
      await asentar(tester);
      await tester.tap(find.text('Borrar').last);
      await asentar(tester);
      expect(find.text('No encontramos lo que buscabas.'), findsOneWidget);

      repo.errorAccion = null;
      await tester.tap(find.text('Borrar'));
      await asentar(tester);
      await tester.tap(find.text('Borrar').last);
      await asentar(tester);
      expect(repo.borradas, ['d1']);
      expect(find.text('Borramos la dirección.'), findsOneWidget);
    });

    testWidgets('mientras borra apaga los botones; salir a mitad no rompe nada', (tester) async {
      repo.puerta = Completer<void>();
      final router = await montar(tester, MisDireccionesScreen(key: UniqueKey()), overrides: conRepo(repo));
      await tester.tap(find.text('Borrar'));
      await asentar(tester);
      await tester.tap(find.text('Borrar').last);
      await tester.pump();
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Editar')).onPressed, isNull);
      router.pop();
      await asentar(tester);
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.borradas, ['d1']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('si no carga, lo dice y deja reintentar', (tester) async {
      repo.errorDirecciones = 'Sin conexión con el servidor.';
      await montar(tester, MisDireccionesScreen(key: UniqueKey()), overrides: conRepo(repo));
      expect(find.text('No pudimos cargar tus direcciones'), findsOneWidget);
      repo.errorDirecciones = null;
      await tester.tap(find.text('Reintentar'));
      await asentar(tester);
      expect(find.text('Principal'), findsOneWidget);
    });
  });

  group('Formulario de dirección', () {
    Future<void> escribir(WidgetTester tester, String etiqueta, String texto) =>
        tester.enterText(find.widgetWithText(TextFormField, etiqueta), texto);

    Future<void> elegir(WidgetTester tester, String campo, String opcion) async {
      await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, campo));
      await asentar(tester);
      await tester.tap(find.text(opcion).last);
      await asentar(tester);
    }

    testWidgets('valida como el backend y guarda una nueva', (tester) async {
      await montar(tester, DireccionFormScreen(key: UniqueKey()), overrides: conRepo(repo));
      expect(find.text('Nueva dirección'), findsOneWidget);
      await tester.tap(find.text('Guardar dirección'));
      await asentar(tester);
      for (final m in [
        'Escribe quién recibe.',
        'Escribe el teléfono de quien recibe.',
        'Elige un municipio de la lista.',
        'Escribe la dirección.',
      ]) {
        expect(find.text(m), findsOneWidget, reason: m);
      }
      await escribir(tester, '¿Quién recibe?', 'Carmen Rosero');
      await escribir(tester, 'Teléfono de quien recibe', '12');
      await asentar(tester);
      expect(find.text('Escribe un teléfono válido (7 a 15 dígitos)'), findsOneWidget);
      await escribir(tester, 'Teléfono de quien recibe', '300 123 4567');
      await elegir(tester, 'Municipio', 'Ipiales');
      await escribir(tester, 'Dirección', 'Carrera 6 # 12-40');
      await escribir(tester, 'Barrio (opcional)', ' Centro ');
      await escribir(tester, 'Indicaciones para la entrega (opcional)', 'Torre 2');
      await tester.tap(find.text('Usarla como dirección principal'));
      await tester.tap(find.text('Guardar dirección'));
      await asentar(tester);
      final d = repo.guardadas.single;
      expect((d.id, d.destinatario, d.telefono, d.municipio, d.barrio, d.indicaciones, d.principal),
          ('', 'Carmen Rosero', '300 123 4567', '52356', 'Centro', 'Torre 2', true));
      expect(find.text('Guardamos tu dirección.'), findsOneWidget);
      expect(find.text('inicio'), findsOneWidget);
    });

    testWidgets('edita una dirección: cambiar de departamento pide otro municipio', (tester) async {
      await montar(tester, DireccionFormScreen(key: UniqueKey(), direccion: DireccionModel.fromJson(direccionJson)),
          overrides: conRepo(repo));
      expect(find.text('Editar dirección'), findsOneWidget);
      expect(find.text('Pasto'), findsOneWidget);
      await elegir(tester, 'Departamento', 'Valle del Cauca');
      await tester.tap(find.text('Guardar dirección'));
      await asentar(tester);
      expect(find.text('Elige un municipio de la lista.'), findsOneWidget);
      await elegir(tester, 'Municipio', 'Cali');
      await tester.tap(find.text('Guardar dirección'));
      await asentar(tester);
      expect((repo.guardadas.single.id, repo.guardadas.single.municipio), ('d1', '76001'));
      expect(find.text('Guardamos los cambios de la dirección.'), findsOneWidget);
    });

    testWidgets('si el servidor rechaza, muestra su mensaje y deja volver a intentar', (tester) async {
      repo
        ..errorGuardar = 'Ya tienes 10 direcciones.'
        ..puerta = Completer<void>();
      await montar(tester, DireccionFormScreen(key: UniqueKey(), direccion: DireccionModel.fromJson(direccionJson)),
          overrides: conRepo(repo));
      await tester.tap(find.text('Guardar dirección'));
      await tester.pump();
      expect(find.text('Guardar dirección'), findsNothing);
      repo.puerta!.complete();
      await asentar(tester);
      expect(find.text('Ya tienes 10 direcciones.'), findsOneWidget);
      expect(find.text('Guardar dirección'), findsOneWidget);
    });

    testWidgets('dos toques seguidos guardan una sola dirección', (tester) async {
      repo.puerta = Completer<void>();
      await montar(tester, DireccionFormScreen(key: UniqueKey(), direccion: DireccionModel.fromJson(direccionJson)),
          overrides: conRepo(repo));
      await tester.tap(find.text('Guardar dirección'));
      await tester.tap(find.text('Guardar dirección'));
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.guardadas, hasLength(1));
    });

    testWidgets('salir mientras guarda no rompe nada', (tester) async {
      repo.puerta = Completer<void>();
      final router = await montar(
          tester, DireccionFormScreen(key: UniqueKey(), direccion: DireccionModel.fromJson(direccionJson)),
          overrides: conRepo(repo));
      await tester.tap(find.text('Guardar dirección'));
      await tester.pump();
      router.pop();
      await asentar(tester);
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.guardadas.single.id, 'd1');
      expect(tester.takeException(), isNull);
    });

    testWidgets('si no cargan los municipios, lo dice y deja reintentar', (tester) async {
      repo.errorDivipola = 'Sin conexión con el servidor.';
      await montar(tester, DireccionFormScreen(key: UniqueKey()), overrides: conRepo(repo));
      expect(find.text('No pudimos cargar los municipios'), findsOneWidget);
      repo.errorDivipola = null;
      await tester.tap(find.text('Reintentar'));
      await asentar(tester);
      expect(find.text('Departamento'), findsOneWidget);
    });
  });
}
