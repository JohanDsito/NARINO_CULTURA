import 'package:flutter/material.dart';

import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';

class CatalogSearchField extends StatelessWidget {
  const CatalogSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return NcSearchField(
      controller: controller,
      onChanged: onChanged,
      onClear: onClear,
      hintText: 'Buscar obras, técnicas o artistas',
      accent: nc.catalogo,
      fillColor: nc.bgGlass,
    );
  }
}
