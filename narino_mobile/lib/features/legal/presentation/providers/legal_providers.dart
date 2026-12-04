import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/router/rutas_abiertas.dart';
import '../../data/legal_service.dart';
import '../../domain/legal_info.dart';
import 'aplazamiento_legal.dart';

final legalServiceProvider = Provider<LegalService>((ref) => LegalService());

/// Las versiones vigentes y la comisión de hoy, para la pantalla de los Términos.
final legalInfoProvider = FutureProvider.autoDispose<LegalInfo>((ref) => ref.read(legalServiceProvider).info());

final aplazamientoLegalProvider = StateNotifierProvider<AplazamientoLegal, bool>((ref) => AplazamientoLegal());

/// Abre «Actualizamos los términos y la política» encima de lo que se esté viendo, si no está abierta ya.
final abrirAceptacionLegalProvider = Provider<void Function()>((ref) => () {
      final router = ref.read(appRouterProvider);
      // La última pantalla abierta, también si llegó con `push`
      if (router.routerDelegate.currentConfiguration.last.matchedLocation == kRutaAceptacionLegal) return;
      router.push(kRutaAceptacionLegal);
    });
