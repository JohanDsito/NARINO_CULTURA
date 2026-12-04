import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/nc_theme.dart';

/// Pestañas internas de una sección de la barra (V-0033): «Artistas | Músicos» y «Tienda | Subastas». Cada pestaña es
/// su propia ruta; tocar la otra la abre en el mismo lugar (`go`, sin apilar).
class NcPestanasSeccion extends StatelessWidget {
  const NcPestanasSeccion({super.key, required this.pestanas, required this.actual});

  /// Etiqueta y ruta de cada pestaña, en orden.
  final List<(String, String)> pestanas;

  /// La ruta de la pantalla que la muestra.
  final String actual;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final indice = pestanas.indexWhere((p) => p.$2 == actual);
    // Fondo propio: el texto no depende del fondo de carnaval que hay detrás (contraste AA en claro y oscuro)
    return Material(
      color: nc.bgCard,
      child: DefaultTabController(
        length: pestanas.length,
        initialIndex: indice,
        child: TabBar(
          labelColor: nc.textPrimary,
          unselectedLabelColor: nc.textSecondary,
          indicatorColor: nc.azul,
          dividerColor: nc.border,
          tabs: [for (final (etiqueta, _) in pestanas) Tab(text: etiqueta)],
          onTap: (i) {
            if (i != indice) context.go(pestanas[i].$2);
          },
        ),
      ),
    );
  }
}
