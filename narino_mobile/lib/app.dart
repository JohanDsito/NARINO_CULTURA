import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/network/connectivity_provider.dart';
import 'core/network/reconnect_refresh.dart';
import 'core/network/session_expiry.dart';
import 'core/providers/theme_provider.dart';
import 'core/push/aviso_push.dart';
import 'core/router/app_router.dart';
import 'core/router/permisos_de_ruta.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/domain/auth_state.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/auth/presentation/providers/session_reset.dart';
import 'features/legal/presentation/widgets/vigia_aceptacion_legal.dart';
import 'features/marketplace/presentation/providers/favorites_provider.dart';
import 'features/notifications/domain/notification_model.dart';
import 'features/notifications/presentation/providers/notifications_provider.dart';
import 'features/notifications/presentation/providers/push_provider.dart';
import 'features/pilot/presentation/providers/pilot_provider.dart';
import 'features/pilot/presentation/widgets/pilot_frame.dart';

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
    avisoSinPermiso.addListener(_onSinPermiso);
    ref.read(pushControllerProvider).escuchar(alTocar: _abrirAviso, enPantalla: _avisoEnPantalla);
  }

  @override
  void dispose() {
    SessionExpiry.notifier.removeListener(_onSessionExpired);
    avisoSinPermiso.removeListener(_onSinPermiso);
    super.dispose();
  }

  /// V-0035: el router sacó a la persona de una ruta que su rol no tiene; se le dice por qué.
  void _onSinPermiso() {
    _messenger.currentState
      ?..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text(sinPermisoDeRuta)));
  }

  /// La sesión expiró: que no queden en pantalla datos de esa persona.
  void _onSessionExpired() => resetUserSession(ref.invalidate);

  /// Tocar un aviso push lleva a lo mismo que tocarlo en la bandeja, y lo marca como leído.
  Future<void> _abrirAviso(AvisoPush aviso) async {
    final n = NotificationModel.fromJson({
      'id': aviso.datos['notification_id'],
      'title': aviso.titulo,
      'body': aviso.texto,
      'data': aviso.datos,
    });
    ref.read(appRouterProvider).push(n.ruta ?? '/notifications');
    if (n.id.isNotEmpty) {
      try {
        await ref.read(notificationsServiceProvider).markRead(n.id);
      } catch (_) {
        // Sigue sin leer en la bandeja: la persona lo ve ahí
      }
    }
    await _recargarBandeja();
  }

  /// Con la app abierta Android no muestra el aviso: se avisa aquí y se actualizan la bandeja y la campana.
  void _avisoEnPantalla(AvisoPush aviso) {
    final texto = [aviso.titulo, aviso.texto].whereType<String>().where((t) => t.isNotEmpty).join('\n');
    _messenger.currentState
      ?..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(texto.isEmpty ? 'Tienes un aviso nuevo.' : texto),
        action: SnackBarAction(label: 'Ver', onPressed: () => _abrirAviso(aviso)),
      ));
    _recargarBandeja();
  }

  Future<void> _recargarBandeja() => ref.read(notificationsProvider.notifier).load();

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Quien entra ve sus datos, no lo que quedó calculado sin sesión
    ref.listen<bool>(authProvider.select((s) => s.status == AuthStatus.authenticated), (antes, ahora) {
      final push = ref.read(pushControllerProvider);
      if (ahora && antes != true) {
        refreshUserData(ref.invalidate);
        push.alEntrar();
        // En la prueba piloto guiada, la prueba queda a nombre de quien entró
        ref.read(pilotControllerProvider.notifier).enlazar();
      }
      // Cerrar sesión ya lo quita; esto cubre la sesión que expira o la cuenta que se borra
      if (!ahora && antes == true) push.alSalir();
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
      // Español de Colombia: los selectores de fecha y hora y los textos propios de Material ya no salen en inglés
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scaffoldMessengerKey: _messenger,
      debugShowCheckedModeBanner: false,
      builder: (context, child) => VigiaAceptacionLegal(child: PilotFrame(child: child!)),
    );
  }
}
