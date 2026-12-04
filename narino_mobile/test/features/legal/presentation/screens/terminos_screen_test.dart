import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/legal/data/legal_service.dart';
import 'package:narino_cultura/features/legal/domain/legal_info.dart';
import 'package:narino_cultura/features/legal/domain/terminos.dart';
import 'package:narino_cultura/features/legal/presentation/providers/legal_providers.dart';
import 'package:narino_cultura/features/legal/presentation/screens/terminos_screen.dart';

import '../../../../support/cobd_harness.dart';

class _Servicio extends LegalService {
  _Servicio(this.respuesta);

  final Future<LegalInfo> Function() respuesta;

  @override
  Future<LegalInfo> info() => respuesta();
}

void main() {
  Future<void> abrir(WidgetTester tester, Future<LegalInfo> Function() respuesta) async {
    cobdPantalla(tester, alto: 20000);
    await tester.pumpWidget(cobdApp(
      const TerminosScreen(),
      overrides: [legalServiceProvider.overrideWithValue(_Servicio(respuesta))],
    ));
    await tester.pump();
  }

  test('el texto es el mismo de la web (terminos.json)', () {
    final web = jsonDecode(File('../Front/Narino_Front/src/pages/terms/terminos.json').readAsStringSync())
        as Map<String, dynamic>;
    expect((web['version'], web['date'], web['intro']), (kTerminosVersion, kTerminosFecha, kTerminosIntro));
    expect(web['commission_zero'], kComisionCero);
    final secciones = web['sections'] as List;
    expect(secciones.length, kTerminos.length);
    for (final (i, s) in secciones.indexed) {
      final app = kTerminos[i];
      expect((s['id'], s['title']), (app.id, app.titulo));
      final bloques = s['blocks'] as List;
      expect(bloques.length, app.bloques.length, reason: app.id);
      for (final (j, b) in bloques.indexed) {
        final a = app.bloques[j];
        expect(b['subtitle'], a.subtitulo, reason: '${app.id} $j');
        expect(b['paragraph'], a.parrafo, reason: '${app.id} $j');
        expect(b['bullets'] ?? const [], a.vinetas, reason: '${app.id} $j');
      }
    }
  });

  test('la versión es la que guarda el backend al aceptar', () {
    final base = File('../Backend/narinocultura_backend/config/settings/base.py').readAsStringSync();
    expect(base, contains('TERMS_VERSION = "$kTerminosVersion"'));
  });

  testWidgets('muestra las secciones abiertas con la comisión de /legal/', (tester) async {
    await abrir(tester, () async => const LegalInfo(terminos: '1.0', privacidad: '1.7', comision: '2.5'));
    await tester.pumpAndSettle();
    expect(find.text('Términos y condiciones'), findsOneWidget);
    expect(find.textContaining('Versión $kTerminosVersion · $kTerminosFecha'), findsOneWidget);
    for (final s in kTerminos) {
      expect(find.text(s.titulo), findsOneWidget, reason: s.id);
    }
    expect(find.text('Muestra las obras.'), findsOneWidget);
    expect(find.text('La plataforma intermedia'), findsOneWidget);
    expect(find.textContaining('Hoy la comisión es de 2,5 % del precio de la obra'), findsNWidgets(2));
    expect(find.textContaining(kComision), findsNothing);
    expect(find.text(kSinComision), findsNothing);
  });

  testWidgets('mientras llega la comisión no inventa una cifra', (tester) async {
    final espera = Completer<LegalInfo>();
    await abrir(tester, () => espera.future);
    expect(find.textContaining('Hoy la comisión es de … %'), findsNWidgets(2));
    espera.complete(const LegalInfo(terminos: '1.0', privacidad: '1.7', comision: '0'));
    await tester.pumpAndSettle();
    // Con 0 no habla de descontarla, en el §2 ni en «Si vendes»
    expect(find.text(kComisionCero), findsNWidgets(2));
    expect(kComisionCero, startsWith('Hoy no cobramos comisión: el artista recibe el precio completo de la obra'));
    expect(find.textContaining('0 %'), findsNothing);
    expect(find.textContaining('Se descuenta'), findsNothing);
  });

  test('una comisión que no es un número no se toma por 0', () {
    expect(conComision('Hoy la comisión es de {comision} %.', 'x'), 'Hoy la comisión es de x %.');
    expect(conComision('Sin cifra.', '0'), 'Sin cifra.');
  });

  testWidgets('si no se pudo consultar la comisión, lo dice', (tester) async {
    await abrir(tester, () async => throw Exception('sin red'));
    await tester.pumpAndSettle();
    expect(find.text(kSinComision), findsOneWidget);
    expect(find.textContaining('Hoy la comisión es de … %'), findsNWidgets(2));
  });
}
