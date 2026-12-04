import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/faltan_datos_para_vender.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';

/// Lo que le falta al artista para vender (V-0037), cuando el backend no deja crear la obra o abrir la subasta: el
/// mensaje del backend y un enlace a la sección del perfil que tiene que completar. Al volver, se intenta de nuevo.
class AvisoFaltanDatosParaVender extends StatelessWidget {
  const AvisoFaltanDatosParaVender({super.key, required this.error});

  final FaltanDatosParaVender error;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NcBanner(accent: context.nc.oroA, icon: Icons.warning_amber_rounded, message: error.mensaje),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => context.push(error.ruta),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Completa tus datos para vender'),
            ),
          ),
        ],
      );
}
