import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';
import 'package:narino_cultura/shared/widgets/design/nc_month_calendar/nc_day_cell.dart';

import '../../../support/covb_app.dart';

Widget _app(Widget w, {ThemeData? theme}) =>
    covbApp(Scaffold(body: Center(child: w)), theme: theme);

void main() {
  group('NcCountdown', () {
    test('format: días y horas, o hh:mm:ss', () {
      expect(NcCountdown.format(const Duration(days: 2, hours: 28)), '3d 4h');
      expect(NcCountdown.format(const Duration(hours: 3, minutes: 12, seconds: 9)),
          '03:12:09');
      expect(NcCountdown.format(Duration.zero), '00:00:00');
    });

    test('spoken: lectura natural para lectores de pantalla', () {
      expect(NcCountdown.spoken(Duration.zero), 'finalizada');
      expect(NcCountdown.spoken(const Duration(days: 2, hours: 4)),
          '2 días 4 horas');
      expect(NcCountdown.spoken(const Duration(hours: 5, minutes: 7)),
          '5 horas 7 minutos');
      expect(NcCountdown.spoken(const Duration(minutes: 12, seconds: 30)),
          '12 minutos 30 segundos');
    });

    testWidgets('descuenta con el reloj y avisa una sola vez al llegar a cero',
        (tester) async {
      // Reloj propio: la prueba no depende de cuánto tarde la máquina en montar el widget (con el reloj real, bajo
      // carga, el objetivo ya había pasado al montar y nunca avisaba).
      var terminado = 0;
      var ahora = DateTime(2026, 12, 1, 10);
      await tester.pumpWidget(_app(NcCountdown(
        target: ahora.add(const Duration(milliseconds: 1500)),
        ahora: () => ahora,
        onFinished: () => terminado++,
        builder: (_, r) => Text('quedan ${r.inSeconds}'),
      )));
      expect(find.text('quedan 1'), findsOneWidget);
      expect(terminado, 0);

      ahora = ahora.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('quedan 0'), findsOneWidget); // quedan 500 ms
      expect(terminado, 0);

      ahora = ahora.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('quedan 0'), findsOneWidget);
      expect(terminado, 1);
      await tester.pump(const Duration(seconds: 3));
      expect(terminado, 1, reason: 'el temporizador se detuvo');
    });

    testWidgets('un objetivo pasado queda en cero y sin temporizador',
        (tester) async {
      await tester.pumpWidget(_app(NcCountdown(
        target: DateTime.now().subtract(const Duration(minutes: 1)),
        builder: (_, r) => Text('r=${r.inSeconds}'),
      )));
      expect(find.text('r=0'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('cambiar el objetivo reinicia la cuenta', (tester) async {
      Widget build(DateTime t) => _app(NcCountdown(
            target: t,
            builder: (_, r) => Text('min=${r.inMinutes}'),
          ));
      await tester.pumpWidget(build(DateTime.now().add(const Duration(minutes: 10, seconds: 30))));
      expect(find.text('min=10'), findsOneWidget);
      await tester.pumpWidget(build(DateTime.now().add(const Duration(minutes: 20, seconds: 30))));
      expect(find.text('min=20'), findsOneWidget);
      // Mismo objetivo: no se reinicia.
      final mismo = DateTime.now().add(const Duration(minutes: 20, seconds: 30));
      await tester.pumpWidget(build(mismo));
      await tester.pumpWidget(build(mismo));
      expect(find.text('min=20'), findsOneWidget);
    });
  });

  group('NcEventItem', () {
    final ahora = DateTime(2026, 5, 20, 12);

    test('formatTime: hoy, mañana y otro día', () {
      expect(NcEventItem.formatTime(DateTime(2026, 5, 20, 19, 5), now: ahora),
          'HOY • 19:05');
      expect(NcEventItem.formatTime(DateTime(2026, 5, 21, 10), now: ahora),
          'MAÑANA • 10:00');
      // 23 de mayo de 2026 es sábado.
      expect(NcEventItem.formatTime(DateTime(2026, 5, 23, 14), now: ahora),
          'SÁB 23 • 14:00');
    });

    test('formatTime sin "now" usa el reloj actual', () {
      final hoy = DateTime.now();
      expect(NcEventItem.formatTime(DateTime(hoy.year, hoy.month, hoy.day, 8, 30)),
          'HOY • 08:30');
    });

    testWidgets('muestra hora, título y descripción y responde al toque',
        (tester) async {
      var n = 0;
      await tester.pumpWidget(_app(NcEventItem(
        time: 'HOY • 19:00',
        title: 'Concierto',
        description: '  Plaza  ',
        onTap: () => n++,
      )));
      expect(find.text('HOY • 19:00'), findsOneWidget);
      expect(find.text('Concierto'), findsOneWidget);
      expect(find.text('Plaza'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Concierto, HOY')), findsOneWidget);
      await tester.tap(find.text('Concierto'));
      expect(n, 1);
    });

    testWidgets('sin descripción o vacía no pinta ese renglón', (tester) async {
      await tester.pumpWidget(_app(const NcEventItem(time: 't', title: 'X')));
      expect(find.byType(Text), findsNWidgets(2));
      await tester.pumpWidget(
          _app(const NcEventItem(time: 't', title: 'X', description: '   ')));
      expect(find.byType(Text), findsNWidgets(2));
    });
  });

  group('NcFormSection', () {
    testWidgets('título, ayuda opcional y campos', (tester) async {
      await tester.pumpWidget(_app(const NcFormSection(
        title: 'Datos',
        hint: 'Completa todo',
        children: [Text('campo 1'), Text('campo 2')],
      )));
      expect(find.text('Datos'), findsOneWidget);
      expect(find.text('Completa todo'), findsOneWidget);
      expect(find.text('campo 2'), findsOneWidget);
    });

    testWidgets('sin ayuda no la pinta', (tester) async {
      await tester.pumpWidget(_app(const NcFormSection(
          title: 'Datos', children: [Text('campo')])));
      expect(find.text('Completa todo'), findsNothing);
    });
  });

  group('NcDayCell', () {
    testWidgets('con onTap es un botón con etiqueta y responde', (tester) async {
      var n = 0;
      await tester.pumpWidget(_app(NcDayCell(
        label: '15',
        semantics: '15 de mayo',
        onTap: () => n++,
      )));
      expect(find.bySemanticsLabel('15 de mayo'), findsOneWidget);
      await tester.tap(find.text('15'));
      expect(n, 1);
    });

    testWidgets('sin onTap queda excluido de la accesibilidad',
        (tester) async {
      await tester.pumpWidget(_app(const NcDayCell(label: '3', muted: true)));
      expect(find.text('3'), findsOneWidget);
      expect(find.byType(NcPressable), findsNothing);
    });

    testWidgets('activo con evento, y hoy, en tema oscuro y claro',
        (tester) async {
      for (final tema in [ThemeData.dark(), ThemeData.light()]) {
        await tester.pumpWidget(_app(
          const Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
                width: 44,
                height: 44,
                child: NcDayCell(label: '1', active: true, hasEvent: true)),
            SizedBox(width: 44, height: 44, child: NcDayCell(label: '2', today: true)),
            SizedBox(
                width: 44,
                height: 44,
                child: NcDayCell(label: '3', hasEvent: true)),
          ]),
          theme: tema,
        ));
        expect(find.text('1'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
      }
    });
  });

  group('NcMonthCalendar', () {
    Widget calendario({
      required DateTime vista,
      required DateTime elegido,
      Set<DateTime> marcados = const {},
      VoidCallback? onPrev,
      VoidCallback? onNext,
      ValueChanged<DateTime>? onSelect,
    }) =>
        _app(SizedBox(
          width: 400,
          child: NcMonthCalendar(
            view: vista,
            selected: elegido,
            markedDays: marcados,
            onPrev: onPrev ?? () {},
            onNext: onNext ?? () {},
            onSelect: onSelect ?? (_) {},
          ),
        ));

    test('soloDia descarta la hora', () {
      expect(soloDia(DateTime(2026, 5, 20, 23, 59)), DateTime(2026, 5, 20));
    });

    testWidgets('muestra el mes, los días de la semana y todos los días',
        (tester) async {
      await tester.pumpWidget(calendario(
          vista: DateTime(2026, 2), elegido: DateTime(2026, 2, 10)));
      expect(find.text('Febrero 2026'), findsOneWidget);
      for (final d in ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb']) {
        expect(find.text(d), findsOneWidget);
      }
      expect(find.text('28'), findsWidgets);
      expect(find.text('29'), findsNothing, reason: '2026 no es bisiesto');
    });

    testWidgets('los días de otro mes aparecen atenuados al inicio',
        (tester) async {
      // 1 de marzo de 2026 es domingo: no hay días previos. Mayo 2026 empieza
      // en viernes: 5 días del mes anterior.
      await tester.pumpWidget(calendario(
          vista: DateTime(2026, 5), elegido: DateTime(2026, 5, 10)));
      expect(find.text('30'), findsNWidgets(2), reason: 'abril + mayo');
    });

    testWidgets('marca los días con eventos y avisa al elegir uno',
        (tester) async {
      DateTime? elegido;
      await tester.pumpWidget(calendario(
        vista: DateTime(2026, 5),
        elegido: DateTime(2026, 5, 10),
        marcados: {DateTime(2026, 5, 12)},
        onSelect: (d) => elegido = d,
      ));
      expect(find.bySemanticsLabel(RegExp('^12 de mayo, con eventos')),
          findsOneWidget);
      await tester.tap(find.bySemanticsLabel(RegExp('^12 de mayo')));
      expect(elegido, DateTime(2026, 5, 12));
    });

    testWidgets('el día de hoy se anuncia como tal', (tester) async {
      final hoy = DateTime.now();
      await tester.pumpWidget(calendario(
          vista: DateTime(hoy.year, hoy.month), elegido: hoy));
      expect(find.bySemanticsLabel(RegExp(', hoy')), findsOneWidget);
    });

    testWidgets('las flechas avisan', (tester) async {
      var prev = 0, next = 0;
      await tester.pumpWidget(calendario(
        vista: DateTime(2026, 5),
        elegido: DateTime(2026, 5, 10),
        onPrev: () => prev++,
        onNext: () => next++,
      ));
      await tester.tap(find.byTooltip('Mes anterior'));
      await tester.tap(find.byTooltip('Mes siguiente'));
      expect((prev, next), (1, 1));
    });
  });
}
