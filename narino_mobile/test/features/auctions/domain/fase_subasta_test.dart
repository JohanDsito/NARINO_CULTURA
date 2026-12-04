import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/auctions/domain/auction_history_params.dart';
import 'package:narino_cultura/features/auctions/presentation/widgets/subasta_ui.dart';

import '../support/auc_model_factory.dart';

void main() {
  group('faseDe', () {
    final ahora = DateTime(2026, 11, 28, 12);

    test('los estados fijos del backend mandan sobre las fechas', () {
      expect(faseDe(aucModel(estado: 'pendiente')), FaseSubasta.pendiente);
      expect(faseDe(aucModel(estado: 'cancelada')), FaseSubasta.cancelada);
      expect(faseDe(aucModel(estado: 'cerrada')), FaseSubasta.cerrada);
    });

    test('activa con inicio futuro es programada', () {
      final a = aucModel(
          inicio: const Duration(days: 1), cierre: const Duration(days: 3));
      expect(faseDe(a), FaseSubasta.programada);
    });

    test('activa entre inicio y cierre está en vivo', () {
      expect(faseDe(aucModel()), FaseSubasta.enVivo);
    });

    test('activa cuya fecha de cierre ya pasó figura como cerrada', () {
      final a = aucModel(
          inicio: const Duration(days: -3), cierre: const Duration(days: -1));
      expect(faseDe(a), FaseSubasta.cerrada);
    });

    test('acepta una hora de referencia explícita', () {
      final a = aucModel();
      // Mucho después del cierre previsto.
      expect(faseDe(a, now: ahora.add(const Duration(days: 400))),
          FaseSubasta.cerrada);
    });
  });

  group('faseLabel', () {
    test('cada fase tiene su etiqueta en español', () {
      expect({for (final f in FaseSubasta.values) f: faseLabel(f)}, {
        FaseSubasta.pendiente: 'En revisión',
        FaseSubasta.programada: 'Próximamente',
        FaseSubasta.enVivo: 'En vivo',
        FaseSubasta.cerrada: 'Finalizada',
        FaseSubasta.cancelada: 'Cancelada',
      });
    });
  });

  group('AuctionHistoryParams', () {
    test('dos parámetros iguales son iguales y comparten hash', () {
      const a = AuctionHistoryParams(mode: 'participante', estado: 'activa');
      const b = AuctionHistoryParams(mode: 'participante', estado: 'activa');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('cambia el modo o el estado y dejan de ser iguales', () {
      const a = AuctionHistoryParams(mode: 'participante');
      expect(a == const AuctionHistoryParams(mode: 'artista'), isFalse);
      expect(
          a == const AuctionHistoryParams(mode: 'participante', estado: 'x'),
          isFalse);
      expect(a == Object(), isFalse);
    });
  });
}
