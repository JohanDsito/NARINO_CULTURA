import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/events/presentation/providers/events_provider.dart';
import 'package:narino_cultura/features/events/presentation/screens/events_screen.dart';

import '../../../support/cobd_eventos.dart';
import '../../../support/cobd_harness.dart';
import '../../../support/pautas_accesibilidad.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';
import 'package:narino_cultura/shared/widgets/design/nc_month_calendar/nc_day_cell.dart';

/// Notificador que arranca con "mostrar pasados" apagado.
class _SinPasados extends EventsNotifier {
  _SinPasados(super.repo) {
    state = state.copyWith(mostrarPasados: false);
  }
}

DateTime _hoy(int hora) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day, hora);
}

void main() {
  late CobdRepoEventos repo;

  Future<void> abrir(WidgetTester tester,
      {String? rol = 'comprador',
      bool sinPasados = false,
      double ancho = 390,
      ThemeData? tema,
      DateTime Function()? ahora}) async {
    cobdPantalla(tester, ancho: ancho);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(cobdApp(
      // Sobre el fondo del shell, como la ve la persona (la pantalla es transparente)
      NcFondoCarnaval(
          child: EventsScreen(key: UniqueKey(), ahora: ahora ?? DateTime.now)),
      tema: tema,
      destinos: ['/events/new', '/events/:id'],
      overrides: [
        eventsRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => rol),
        if (sinPasados)
          eventsProvider.overrideWith((ref) => _SinPasados(repo)),
      ],
    ));
    await tester.pumpAndSettle();
  }

  setUp(() {
    repo = CobdRepoEventos(eventos: [
      cobdEvento(
          id: 'hoy',
          nombre: 'Concierto de Marimba',
          tipo: 'concierto',
          fecha: _hoy(19)),
      cobdEvento(
          id: 'semana',
          nombre: 'Taller de Barniz',
          tipo: 'taller',
          fecha: DateTime.now().add(const Duration(days: 3))),
      cobdEvento(
          id: 'lejos',
          nombre: 'Gran Feria Final',
          tipo: 'feria',
          fecha: DateTime.now().add(const Duration(days: 20))),
      cobdEvento(
          id: 'viejo',
          nombre: 'Muestra Antigua',
          tipo: 'exposicion',
          fecha: DateTime.now().subtract(const Duration(days: 30)),
          pasado: true,
          publicado: false),
    ]);
  });

  testWidgets('al abrir carga la agenda (todos, también pasados) y muestra '
      'el calendario con los eventos de hoy', (tester) async {
    await abrir(tester);

    expect(repo.consultas.first, (tipo: null, pasados: true));
    expect(find.text('AGENDA CULTURAL'), findsOneWidget);
    expect(find.textContaining('Eventos del '), findsOneWidget);
    expect(find.text('Concierto de Marimba'), findsOneWidget);
    // Los de otros días no se listan hasta elegir ese día.
    expect(find.text('Gran Feria Final'), findsNothing);
  });

  testWidgets('mientras carga muestra un indicador de progreso',
      (tester) async {
    final puerta = Completer<void>();
    repo.puerta = puerta.future;
    cobdPantalla(tester);
    await tester.pumpWidget(cobdApp(const EventsScreen(), overrides: [
      eventsRepositoryProvider.overrideWithValue(repo),
      currentUserRoleProvider.overrideWith((ref) async => null),
    ]));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    puerta.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('si ya estaba apagado "mostrar pasados" lo vuelve a encender '
      'y recarga', (tester) async {
    await abrir(tester, sinPasados: true);
    expect(repo.consultas.first.pasados, isTrue);
  });

  testWidgets('con error y sin datos muestra el mensaje y Reintentar recarga',
      (tester) async {
    repo.error = 'Sin conexión';
    await abrir(tester);

    expect(find.text('No pudimos cargar la agenda'), findsOneWidget);
    expect(find.text('Sin conexión'), findsOneWidget);

    repo.error = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('No pudimos cargar la agenda'), findsNothing);
    expect(find.text('Concierto de Marimba'), findsOneWidget);
  });

  testWidgets('el botón de la barra alterna entre calendario y lista',
      (tester) async {
    await abrir(tester);
    expect(find.byTooltip('Ver como lista'), findsOneWidget);

    await tester.tap(find.byTooltip('Ver como lista'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Ver como calendario'), findsOneWidget);
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Esta semana'), findsOneWidget);
    expect(find.text('Más adelante'), findsOneWidget);
    expect(find.text('Taller de Barniz'), findsOneWidget);
    expect(find.text('Gran Feria Final'), findsOneWidget);

    await tester.tap(find.byTooltip('Ver como calendario'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ver como lista'), findsOneWidget);
  });

  testWidgets('en la lista los eventos pasados se muestran bajo demanda',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Ver como lista'));
    await tester.pumpAndSettle();

    expect(find.text('Muestra Antigua'), findsNothing);
    await tester.tap(find.text('Ver eventos pasados (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Muestra Antigua'), findsOneWidget);
    expect(find.text('Borrador'), findsOneWidget);

    await tester.tap(find.text('Ocultar eventos pasados'));
    await tester.pumpAndSettle();
    expect(find.text('Muestra Antigua'), findsNothing);
  });

  testWidgets('el calendario cambia de mes con las flechas', (tester) async {
    await abrir(tester);
    final mes = DateTime.now();
    final siguiente = DateTime(mes.year, mes.month + 1);

    await tester.tap(find.byTooltip('Mes siguiente'));
    await tester.pumpAndSettle();
    expect(find.textContaining('${siguiente.year}'), findsWidgets);

    await tester.tap(find.byTooltip('Mes anterior'));
    await tester.tap(find.byTooltip('Mes anterior'));
    await tester.pumpAndSettle();
    final anterior = DateTime(mes.year, mes.month - 1);
    expect(find.textContaining('${anterior.year}'), findsWidgets);
  });

  testWidgets('elegir un día sin eventos explica que está vacío',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Mes siguiente'));
    await tester.pumpAndSettle();
    final ahora = DateTime.now();
    final mes = DateTime(ahora.year, ahora.month + 1);
    // Un día del mes siguiente en el que no cae ningún evento de prueba.
    final dia = [for (var d = 10; d <= 28; d++) d].firstWhere((d) => !repo
        .eventos
        .any((e) => e.fecha.year == mes.year && e.fecha.month == mes.month && e.fecha.day == d));

    await tester.tap(find.text('$dia').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('No hay eventos este día'), findsOneWidget);
  });

  testWidgets('el filtro por tipo pide ese tipo al servidor y se quita al '
      'tocarlo otra vez', (tester) async {
    await abrir(tester, ancho: 1000);

    await tester.tap(find.text('Concierto').first);
    await tester.pumpAndSettle();
    expect(repo.consultas.last.tipo, 'concierto');

    await tester.tap(find.text('Concierto').first);
    await tester.pumpAndSettle();
    expect(repo.consultas.last.tipo, isNull);

    await tester.tap(find.text('Taller').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Todos').first);
    await tester.pumpAndSettle();
    expect(repo.consultas.last.tipo, isNull);
  });

  testWidgets('la búsqueda filtra con retardo, y el botón X la borra',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Ver como lista'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'barniz');
    // Antes del retardo todavía se ven todos.
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Gran Feria Final'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Taller de Barniz'), findsOneWidget);
    expect(find.text('Gran Feria Final'), findsNothing);

    await tester.tap(find.byTooltip('Borrar búsqueda'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Gran Feria Final'), findsOneWidget);
    expect(find.byTooltip('Borrar búsqueda'), findsNothing);
  });

  testWidgets('una búsqueda sin resultados lo dice en la lista',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Ver como lista'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Nada con esa búsqueda'), findsOneWidget);
  });

  testWidgets('sin eventos próximos la lista invita a volver pronto',
      (tester) async {
    repo.eventos = [];
    await abrir(tester);
    await tester.tap(find.byTooltip('Ver como lista'));
    await tester.pumpAndSettle();

    expect(find.text('No hay eventos próximos'), findsOneWidget);
  });

  testWidgets('sin próximos pero con pasados ofrece verlos', (tester) async {
    repo.eventos = [repo.eventos.last];
    await abrir(tester);
    await tester.tap(find.byTooltip('Ver como lista'));
    await tester.pumpAndSettle();

    expect(find.text('No hay eventos próximos'), findsOneWidget);
    await tester.tap(find.text('Ver eventos pasados'));
    await tester.pumpAndSettle();
    expect(find.text('Muestra Antigua'), findsOneWidget);
  });

  testWidgets('tocar un evento abre su detalle', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Concierto de Marimba'));
    await tester.pumpAndSettle();
    expect(find.text('DESTINO /events/hoy'), findsOneWidget);
  });

  testWidgets('artistas, gestores y admin ven "Publicar evento"; '
      'compradores y anónimos no', (tester) async {
    for (final rol in ['artista', 'gestor', 'admin']) {
      await abrir(tester, rol: rol);
      expect(find.byTooltip('Publicar evento'), findsOneWidget, reason: rol);
    }
    await abrir(tester, rol: 'comprador');
    expect(find.byTooltip('Publicar evento'), findsNothing);
    await abrir(tester, rol: null);
    expect(find.byTooltip('Publicar evento'), findsNothing);
  });

  testWidgets('"Publicar evento" abre el formulario', (tester) async {
    await abrir(tester, rol: 'gestor');
    await tester.tap(find.byTooltip('Publicar evento'));
    await tester.pumpAndSettle();
    expect(find.text('DESTINO /events/new'), findsOneWidget);
  });

  testWidgets('jalar para refrescar vuelve a pedir los eventos',
      (tester) async {
    await abrir(tester);
    final antes = repo.consultas.length;
    await tester.fling(find.byType(ListView).first, const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(repo.consultas.length, greaterThan(antes));
  });

  // RNF09 (a)
  testWidgets('cumple las pautas de accesibilidad en claro y oscuro', (tester) async {
    // Reloj fijo: diciembre de 2026 empieza en martes y el calendario muestra el 29 y el 30 de noviembre, inactivos
    await expectPautasAccesibilidad(
        tester, (tema) => abrir(tester, tema: tema, ahora: () => DateTime(2026, 12, 15)));
  });

  // RNF09 (a): el tamaño de cada día del calendario según el ancho del teléfono
  testWidgets('cada día mide 48 × 48 en 390 de ancho; en 360 mide 46,9 (el máximo que cabe)', (tester) async {
    Size dia() => tester.getSize(find.byType(NcDayCell).first);
    DateTime diciembre() => DateTime(2026, 12, 15);
    await abrir(tester, ahora: diciembre);
    expect(dia().width, greaterThanOrEqualTo(48));
    expect(dia().height, greaterThanOrEqualTo(48));
    await abrir(tester, ancho: 360, ahora: diciembre);
    // 360 − 2 × 8 de margen − 2 × 8 de relleno = 328, entre 7 días
    expect(dia().width, closeTo(328 / 7, 0.1));
  });

  // Los días de otro mes no se tocan: TalkBack los anuncia deshabilitados, con su fecha
  testWidgets('los días del mes anterior se anuncian deshabilitados y sin acción', (tester) async {
    final semantica = tester.ensureSemantics();
    await abrir(tester, ahora: () => DateTime(2026, 12, 15));
    expect(
      tester.getSemantics(find.bySemanticsLabel('29 de noviembre')),
      matchesSemantics(label: '29 de noviembre', hasEnabledState: true, isEnabled: false),
    );
    semantica.dispose();
  });
}
