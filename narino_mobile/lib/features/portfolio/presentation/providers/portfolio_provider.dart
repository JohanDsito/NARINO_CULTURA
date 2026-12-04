import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/portfolio_repository.dart';
import '../../domain/portfolio_item_model.dart';

final portfolioRepositoryProvider =
    Provider<PortfolioRepository>((ref) => PortfolioRepository());

/// «Fotos y videos» propios, en su orden.
final miPortafolioProvider =
    FutureProvider.autoDispose<List<PortfolioItemModel>>(
        (ref) => ref.read(portfolioRepositoryProvider).getMyPortfolio());

/// «Fotos y videos» públicos de un artista (por su slug).
final portafolioArtistaProvider = FutureProvider.autoDispose
    .family<List<PortfolioItemModel>, String>((ref, slug) =>
        ref.read(portfolioRepositoryProvider).getArtistPortfolio(slug));

/// Lee los bytes del archivo elegido (se reemplaza en las pruebas).
final leerBytesArchivoProvider = Provider<Future<Uint8List> Function(XFile)>(
    (ref) => (archivo) => archivo.readAsBytes());
