import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/user_role_provider.dart';
import 'musician_provider.dart';

/// Cuenta una vista de una obra musical cuando la persona abre uno de sus enlaces, como `useWorkViewCounter` en
/// la web (#269).
///
/// Solo con sesión (el endpoint lo exige) y una vez por obra mientras la app está abierta, para no inflar la
/// popularidad del músico. Si el servidor falla, la marca se quita y la próxima apertura lo vuelve a intentar; no
/// se avisa a la persona porque no es algo que ella pidió.
class ContadorVistasObra {
  ContadorVistasObra(this._ref);

  final Ref _ref;
  final _contadas = <String>{};

  /// Nadie la espera (se llama al abrir el enlace), así que ningún error sale de aquí.
  Future<void> contar(String obraId) async {
    var marcada = false;
    try {
      final miId = await _ref.read(currentUserIdProvider.future);
      if (miId == null || !_contadas.add(obraId)) return;
      marcada = true;
      await _ref.read(musicianRepositoryProvider).registerWorkView(obraId);
    } catch (_) {
      if (marcada) _contadas.remove(obraId);
    }
  }
}

final contadorVistasObraProvider =
    Provider<ContadorVistasObra>((ref) => ContadorVistasObra(ref));
