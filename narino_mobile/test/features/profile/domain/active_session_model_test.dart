import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/profile/domain/active_session_model.dart';

void main() {
  group('ActiveSessionModel.fromJson: dispositivo', () {
    final casos = <String, Map<String, dynamic>>{
      'dispositivo': {'dispositivo': 'D1'},
      'device': {'device': 'D1'},
      'user_agent': {'user_agent': 'D1'},
      'userAgent': {'userAgent': 'D1'},
      'ip': {'ip': 'D1'},
    };
    casos.forEach((clave, json) {
      test('lee el dispositivo de "$clave"', () {
        expect(ActiveSessionModel.fromJson(json).device, 'D1');
      });
    });

    test('prioriza dispositivo sobre device', () {
      final s = ActiveSessionModel.fromJson(
          {'dispositivo': 'A', 'device': 'B', 'ip': 'C'});
      expect(s.device, 'A');
    });

    test('usa "Dispositivo" cuando no hay ninguna clave', () {
      expect(ActiveSessionModel.fromJson({}).device, 'Dispositivo');
    });
  });

  group('ActiveSessionModel.fromJson: sesión actual', () {
    for (final clave in ['is_current', 'isCurrent', 'current', 'actual']) {
      test('"$clave": true marca la sesión como actual', () {
        expect(ActiveSessionModel.fromJson({clave: true}).isCurrent, isTrue);
      });
    }

    test('por defecto no es la actual', () {
      expect(ActiveSessionModel.fromJson({}).isCurrent, isFalse);
    });

    test('un valor distinto de true (p. ej. "true") no cuenta', () {
      expect(ActiveSessionModel.fromJson({'is_current': 'true'}).isCurrent,
          isFalse);
    });
  });

  group('ActiveSessionModel.fromJson: id y fecha', () {
    test('convierte el id a texto y usa "" si falta', () {
      expect(ActiveSessionModel.fromJson({'id': 12}).id, '12');
      expect(ActiveSessionModel.fromJson({}).id, '');
    });

    final claves = [
      'created_at',
      'createdAt',
      'login_at',
      'loginAt',
      'last_seen',
      'lastSeen',
      'fecha',
    ];
    for (final clave in claves) {
      test('lee la fecha de "$clave"', () {
        final s = ActiveSessionModel.fromJson({clave: '2025-03-04T05:06:07'});
        expect(s.createdAt, DateTime(2025, 3, 4, 5, 6, 7));
      });
    }

    test('una "fecha" sin hora se toma a medianoche', () {
      final s = ActiveSessionModel.fromJson(
          {'fecha': '2025-03-04', 'hora': '10:30:00'});
      expect(s.createdAt, DateTime(2025, 3, 4));
    });

    test('con fecha ilegible y hora usa la fecha de ahora', () {
      final antes = DateTime.now();
      final s = ActiveSessionModel.fromJson(
          {'created_at': 'ayer', 'fecha': 'ayer', 'hora': '10:30'});
      expect(s.createdAt.isBefore(antes), isFalse);
    });

    test('sin fecha usa la fecha de ahora', () {
      final antes = DateTime.now();
      final s = ActiveSessionModel.fromJson({});
      expect(s.createdAt.isBefore(antes), isFalse);
    });

    test('combina "fecha" y "hora" válidas si created_at no sirve', () {
      final s = ActiveSessionModel.fromJson({
        'created_at': 'no-fecha',
        'fecha': '2025-03-04',
        'hora': '10:30:00',
      });
      expect(s.createdAt, DateTime(2025, 3, 4, 10, 30));
    });
  });
}
