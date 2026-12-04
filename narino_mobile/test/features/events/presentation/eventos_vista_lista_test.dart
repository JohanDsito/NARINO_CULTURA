import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/events/presentation/screens/events_screen/eventos_vista_lista.dart';

import '../../../support/cobd_eventos.dart';
import '../../../support/covb_app.dart';
import '../../../support/pantalla_movil.dart';

void main() {
  testWidgets('los eventos pasados se listan del más reciente al más antiguo',
      (tester) async {
    pantallaMovil(tester);
    final hoy = DateTime.now();
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: SingleChildScrollView(
          child: EventosVistaLista(
            eventos: [
              cobdEvento(
                  id: '1',
                  nombre: 'Antiguo',
                  fecha: hoy.subtract(const Duration(days: 30)),
                  pasado: true),
              cobdEvento(
                  id: '2',
                  nombre: 'Reciente',
                  fecha: hoy.subtract(const Duration(days: 2)),
                  pasado: true),
              cobdEvento(id: '3', nombre: 'Próximo'),
            ],
            verPasados: true,
            onTogglePasados: () {},
            hayBusqueda: false,
          ),
        ),
      ),
      theme: AppTheme.light,
    ));
    await tester.pumpAndSettle();

    final reciente = tester.getTopLeft(find.text('Reciente')).dy;
    final antiguo = tester.getTopLeft(find.text('Antiguo')).dy;
    expect(reciente, lessThan(antiguo));
  });
}
