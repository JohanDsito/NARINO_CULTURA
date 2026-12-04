import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/storage_utils.dart';
import '../../data/account_security_repository.dart';
import 'account_security_provider.dart';
import '../../../../core/providers/sin_estado_tras_desechar.dart';

final deleteAccountProvider =
    StateNotifierProvider<DeleteAccountNotifier, AsyncValue<void>>(
  (ref) => DeleteAccountNotifier(ref.read(accountSecurityRepositoryProvider)),
);

/// Elimina la cuenta. Lo que impide eliminarla (subastas en curso, ventas o compras sin entregar, reclamos) lo decide
/// el backend, que responde 409 con la lista (V-0037): la app no repite la regla.
class DeleteAccountNotifier extends StateNotifier<AsyncValue<void>>
    with SinEstadoTrasDesechar<AsyncValue<void>> {
  DeleteAccountNotifier(this._repo) : super(const AsyncValue.data(null));

  final AccountSecurityRepository _repo;

  Future<void> submit({required String password}) async {
    state = const AsyncValue.loading();
    try {
      await _repo.deleteAccount(password: password);
      await StorageUtils.clearTokens();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}
