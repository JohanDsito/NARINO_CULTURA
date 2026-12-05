import '../../../../../core/theme/nc_theme.dart';

/// El color de la insignia de un reclamo, como en la web (`ESTADO_DEL_RECLAMO`); la etiqueta la da el backend.
NcAccent acentoDelReclamo(NcColors nc, String estado) => switch (estado) {
      'ABIERTO' => nc.tomateA,
      'POR_REEMBOLSAR' => nc.oroA,
      'REEMBOLSADO' => nc.azulA,
      _ => nc.magentaA,
    };
