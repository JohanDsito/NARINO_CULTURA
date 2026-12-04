import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/shipping_repository.dart';
import '../../domain/direccion_model.dart';
import '../../domain/divipola_model.dart';
import '../../domain/envios_model.dart';

final shippingRepositoryProvider = Provider<ShippingRepository>((ref) => ShippingRepository());

/// «Mis direcciones», con la principal primero (así las ordena el backend).
final direccionesProvider = FutureProvider.autoDispose<List<DireccionModel>>(
    (ref) => ref.read(shippingRepositoryProvider).getDirecciones());

/// Departamentos y municipios del DANE: no cambian mientras la app está abierta.
final divipolaProvider = FutureProvider<DivipolaModel>((ref) => ref.read(shippingRepositoryProvider).getDivipola());

/// «Envíos» del artista; `null` si todavía no los configura.
final enviosProvider = FutureProvider.autoDispose<EnviosModel?>((ref) => ref.read(shippingRepositoryProvider).getEnvios());
