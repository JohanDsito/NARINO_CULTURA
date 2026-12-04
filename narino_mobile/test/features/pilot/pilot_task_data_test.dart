import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/pilot/domain/pilot_task.dart';
import 'package:narino_cultura/features/pilot/domain/pilot_task_data.dart';
import 'package:narino_cultura/features/pilot/domain/pilot_task_link.dart';
import 'package:narino_cultura/features/pilot/domain/pilot_task_page.dart';

import '../../support/pilot_falso.dart';

void main() {
  group('«Datos para esta tarea» (V-0036)', () {
    test('lee lo que manda el backend para la T5', () {
      final datos = PilotTaskData.fromJson(datosT5Json())!;
      expect(datos.datos.single.etiqueta, 'Obra');
      expect(datos.datos.single.valor, 'Cuy de barro');
      expect(datos.pagina!.etiqueta, 'Ver la obra');
      expect(datos.pagina!.ruta, '/artworks/obra-1');
      expect(datos.pago!.titulo, 'Pago de prueba: no se cobra dinero real');
      expect(datos.pago!.datos.first.valor, '4242 4242 4242 4242');
      expect(datos.pago!.notas, hasLength(2));
      expect(datos.notas.single, contains('¡Pago confirmado!'));
      expect(datos.enlaces, isEmpty);
    });

    test('la tarea los trae en `data`, y la T1 y la T2 no traen', () {
      final conDatos = PilotTask.fromJson({'id': 'T5', 'data': datosT5Json()});
      expect(conDatos.datos!.pago, isNotNull);
      expect(PilotTask.fromJson({'id': 'T1', 'data': null}).datos, isNull);
      expect(PilotTask.fromJson({'id': 'T1'}).datos, isNull);
    });

    test('lo que no viene con la forma esperada se ignora', () {
      expect(PilotTaskData.fromJson('texto'), isNull);
      final raro = PilotTaskData.fromJson({
        'items': ['no es un par', {'label': 'Género'}],
        'notes': 'no es una lista',
        'payment': 'no es un objeto',
        'links': [7, {'label': 'Afiche', 'url': 'https://narinocultura.uk/material-piloto/afiche-ejemplo.png'}],
        'page': ['no es un objeto'],
      })!;
      expect(raro.datos.single.etiqueta, 'Género');
      expect(raro.datos.single.valor, '');
      expect(raro.notas, isEmpty);
      expect(raro.pago, isNull);
      expect(raro.enlaces.single.etiqueta, 'Afiche');
      expect(raro.pagina, isNull);
      final vacio = PilotTaskData.fromJson({'payment': <String, dynamic>{}, 'page': <String, dynamic>{}})!;
      expect(vacio.datos, isEmpty);
      expect(vacio.enlaces, isEmpty);
      expect(vacio.pago!.titulo, '');
      expect(vacio.pago!.datos, isEmpty);
      expect(vacio.pago!.notas, isEmpty);
      expect(vacio.pagina!.ruta, '');
    });

    test('solo se abren enlaces http(s) con sitio', () {
      PilotTaskLink enlace(String url) => PilotTaskLink.fromJson({'label': 'x', 'url': url});
      expect(enlace('https://narinocultura.uk/material-piloto/obra-ejemplo-1.jpg').uri, isNotNull);
      expect(enlace('http://localhost:5173/material-piloto/obra-ejemplo-1.jpg').uri, isNotNull);
      expect(enlace('javascript:alert(1)').uri, isNull);
      expect(enlace('intent://abrir#Intent;end').uri, isNull);
      expect(enlace('https:///sin-sitio').uri, isNull);
      expect(enlace('http://[').uri, isNull);
      expect(PilotTaskLink.fromJson({}).uri, isNull);
    });

    test('la pantalla es una ruta de la app, no otro sitio', () {
      PilotTaskPage pagina(String ruta) => PilotTaskPage(etiqueta: 'Ver la obra', ruta: ruta);
      expect(pagina('/artworks/obra-1').esInterna, isTrue);
      expect(pagina('//otro.sitio/artworks/1').esInterna, isFalse);
      expect(pagina('https://otro.sitio/artworks/1').esInterna, isFalse);
      expect(PilotTaskPage.fromJson({}).esInterna, isFalse);
    });
  });
}
