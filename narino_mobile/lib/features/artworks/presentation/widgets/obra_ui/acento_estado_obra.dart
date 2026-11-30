import '../../../../../core/theme/nc_theme.dart';

/// El color de cada estado de obra, en un solo lugar: el catálogo, "Mis obras" y el detalle lo muestran igual.
NcAccent acentoEstadoObra(NcColors nc, String estado) => switch (estado) {
      'en_subasta' => nc.subastas,
      'vendida' => nc.tomateA,
      'inactiva' => nc.azulA,
      _ => nc.successA,
    };
