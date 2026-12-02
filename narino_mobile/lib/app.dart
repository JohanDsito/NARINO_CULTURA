import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/network/connectivity_provider.dart';
import 'core/network/reconnect_refresh.dart';
import 'core/network/session_expiry.dart';
import 'core/providers/theme_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/domain/auth_state.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/auth/presentation/providers/session_reset.dart';
import 'features/marketplace/presentation/providers/favorites_provider.dart';

class NarinoCulturaApp extends ConsumerStatefulWidget {
  const NarinoCulturaApp({super.key});

  @override
  ConsumerState<NarinoCulturaApp> createState() => _NarinoCulturaAppState();
}

class _NarinoCulturaAppState extends ConsumerState<NarinoCulturaApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  @override
  void initState() {
    super.initState();
    SessionExpiry.notifier.addListener(_onSessionExpired);
  }

  @override
  void dispose() {
    SessionExpiry.notifier.removeListener(_onSessionExpired);
    super.dispose();
  }

  /// La sesión expiró: que no queden en pantalla datos de esa persona.
  void _onSessionExpired() => resetUserSession(ref.invalidate);

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Quien entra ve sus datos, no lo que quedó calculado sin sesión
    ref.listen<bool>(authProvider.select((s) => s.status == AuthStatus.authenticated), (antes, ahora) {
      if (ahora && antes != true) refreshUserData(ref.invalidate);
    });

    // Un corazón que falla (en el catálogo, el detalle o Favoritos) se avisa
    // una sola vez desde aquí; antes no pasaba nada visible.
    ref.listen<String?>(favoritesProvider.select((s) => s.actionError),
        (_, error) {
      if (error == null) return;
      _messenger.currentState
        ?..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(error)));
      ref.read(favoritesProvider.notifier).clearActionError();
    });

    // Al volver la red se recarga sola lo que falló (MO-DISP-02); antes había
    // que tocar Reintentar o deslizar en cada pantalla.
    ref.listen<AsyncValue<bool>>(connectivityProvider, (previous, next) {
      final volvio = previous?.valueOrNull == false && next.valueOrNull == true;
      if (!volvio) return;
      if (refreshAfterReconnect(ref) > 0) {
        _messenger.currentState
          ?..clearSnackBars()
          ..showSnackBar(const SnackBar(
            content: Text('Conexión recuperada. Actualizando…'),
          ));
      }
    });

    return MaterialApp.router(
      title: AppConstants.appName,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      scaffoldMessengerKey: _messenger,
      debugShowCheckedModeBanner: false,
    );
  }
}
