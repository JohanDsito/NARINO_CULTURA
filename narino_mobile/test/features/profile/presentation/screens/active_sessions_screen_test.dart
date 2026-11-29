import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/profile/data/account_security_repository.dart';
import 'package:narino_cultura/features/profile/presentation/providers/account_security_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/active_sessions_screen.dart';
import 'package:narino_cultura/features/profile/presentation/screens/active_sessions_screen/session_card.dart';

import '../../../../support/profile_pump.dart';
import '../../../../support/test_helpers.dart';

class _MockSecurity extends Mock implements AccountSecurityRepository {}

ActiveSessionModel _s(String id,
        {bool actual = false, String device = 'Chrome', DateTime? fecha}) =>
    ActiveSessionModel(
      id: id,
      device: device,
      createdAt: fecha ?? DateTime(2025, 3, 4, 15, 7),
      isCurrent: actual,
    );

void main() {
  late _MockSecurity repo;

  setUp(() => repo = _MockSecurity());

  Future<void> abrir(WidgetTester tester) async {
    await pumpProfileRouted(
      tester,
      const ActiveSessionsScreen(),
      overrides: [accountSecurityRepositoryProvider.overrideWithValue(repo)],
    );
    await tester.pumpAndSettle();
  }

  testWidgets('muestra el indicador de carga al principio', (tester) async {
    when(() => repo.getActiveSessions()).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return [];
    });

    await pumpProfileRouted(tester, const ActiveSessionsScreen(), overrides: [
      accountSecurityRepositoryProvider.overrideWithValue(repo),
    ]);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('sin sesiones muestra el mensaje vacío', (tester) async {
    when(() => repo.getActiveSessions()).thenAnswer((_) async => []);

    await abrir(tester);

    expect(find.text('No hay sesiones activas para mostrar.'), findsOneWidget);
  });

  testWidgets('lista las sesiones con fecha, hora y marca la actual',
      (tester) async {
    when(() => repo.getActiveSessions()).thenAnswer((_) async => [
          _s('1', actual: true, device: 'App Android'),
          _s('2', device: 'Chrome Windows'),
        ]);

    await abrir(tester);

    expect(find.text('App Android'), findsOneWidget);
    expect(find.text('Chrome Windows'), findsOneWidget);
    expect(find.text('04/03/2025'), findsNWidgets(2));
    expect(find.text('15:07'), findsNWidgets(2));
    expect(find.text('ACTUAL'), findsOneWidget);
    expect(find.text('Sesión actual'), findsOneWidget);
    expect(find.text('Cerrar esta sesión'), findsOneWidget);
  });

  testWidgets('la sesión actual no se puede cerrar', (tester) async {
    when(() => repo.getActiveSessions())
        .thenAnswer((_) async => [_s('1', actual: true)]);

    await abrir(tester);

    final boton = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
    expect(boton.onPressed, isNull);
  });

  testWidgets('cerrar otra sesión la revoca y recarga la lista',
      (tester) async {
    var lista = [_s('1', actual: true), _s('2', device: 'Otro equipo')];
    when(() => repo.getActiveSessions()).thenAnswer((_) async => lista);
    when(() => repo.revokeSession('2')).thenAnswer((_) async {
      lista = [_s('1', actual: true)];
    });
    await abrir(tester);

    await tester.tap(find.text('Cerrar esta sesión'));
    await tester.pumpAndSettle();

    verify(() => repo.revokeSession('2')).called(1);
    expect(find.text('Otro equipo'), findsNothing);
  });

  testWidgets('"Cerrar otras" revoca las demás sesiones', (tester) async {
    var lista = [_s('1', actual: true), _s('2')];
    when(() => repo.getActiveSessions()).thenAnswer((_) async => lista);
    when(() => repo.revokeOtherSessions()).thenAnswer((_) async {
      lista = [_s('1', actual: true)];
    });
    await abrir(tester);

    await tester.tap(find.text('Cerrar otras'));
    await tester.pumpAndSettle();

    verify(() => repo.revokeOtherSessions()).called(1);
    expect(find.text('Cerrar esta sesión'), findsNothing);
  });

  testWidgets('un error muestra el mensaje y "Reintentar" recarga',
      (tester) async {
    var intentos = 0;
    when(() => repo.getActiveSessions()).thenAnswer((_) async {
      intentos++;
      if (intentos == 1) throw 'Sin conexión';
      return [_s('1', device: 'Equipo recuperado')];
    });

    await abrir(tester);
    expect(find.text('Sin conexión'), findsOneWidget);
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Cerrar otras'))
            .onPressed,
        isNotNull);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Equipo recuperado'), findsOneWidget);
  });

  testWidgets('"Cerrar otras" se deshabilita mientras carga', (tester) async {
    when(() => repo.getActiveSessions()).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return [];
    });

    await pumpProfileRouted(tester, const ActiveSessionsScreen(), overrides: [
      accountSecurityRepositoryProvider.overrideWithValue(repo),
    ]);

    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Cerrar otras'))
            .onPressed,
        isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('arrastrar hacia abajo recarga las sesiones', (tester) async {
    var llamadas = 0;
    when(() => repo.getActiveSessions()).thenAnswer((_) async {
      llamadas++;
      // Suficientes sesiones para que la lista tenga desplazamiento.
      return [for (var i = 0; i < 20; i++) _s('$i')];
    });
    await abrir(tester);
    final antes = llamadas;

    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(llamadas, antes + 1);
  });

  group('SessionCard', () {
    testWidgets('una sesión cerrable invoca onClose', (tester) async {
      var cerrada = 0;
      await tester.pumpWidget(wrap(Scaffold(
        body: SessionCard(
          session: _s('1', device: 'Equipo'),
          onClose: () => cerrada++,
          dateText: '01/01/2025',
          timeText: '10:00',
        ),
      )));

      await tester.tap(find.text('Cerrar esta sesión'));

      expect(cerrada, 1);
      expect(find.text('ACTUAL'), findsNothing);
    });

    testWidgets('en modo oscuro también se dibuja', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: SessionCard(
            session: _s('1', actual: true),
            onClose: null,
            dateText: '01/01/2025',
            timeText: '10:00',
          ),
        ),
      ));

      expect(find.text('ACTUAL'), findsOneWidget);
      expect(find.text('Sesión actual'), findsOneWidget);
    });
  });
}
