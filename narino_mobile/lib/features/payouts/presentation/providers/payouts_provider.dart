import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/payouts_repository.dart';
import '../../domain/datos_de_pago_model.dart';
import '../../domain/mis_pagos_model.dart';

final payoutsRepositoryProvider = Provider<PayoutsRepository>((ref) => PayoutsRepository());

/// «Mis pagos» del artista.
final misPagosProvider = FutureProvider.autoDispose<MisPagosModel>(
    (ref) => ref.read(payoutsRepositoryProvider).getMisPagos());

/// Sus datos de pago, o `null` si todavía no los registra.
final datosDePagoProvider = FutureProvider.autoDispose<DatosDePagoModel?>(
    (ref) => ref.read(payoutsRepositoryProvider).getDatosDePago());
