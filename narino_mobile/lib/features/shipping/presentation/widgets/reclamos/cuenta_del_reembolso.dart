import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../payouts/domain/datos_de_pago_model.dart';
import '../../../../payouts/presentation/screens/payout_account_screen/datos_de_pago_form.dart';
import '../../../domain/reclamo_model.dart';
import '../../providers/shipping_provider.dart';

/// La cuenta donde el comprador recibe el reembolso por transferencia: solo cuando se la piden. Los mismos campos y
/// reglas de «Datos de pago».
class CuentaDelReembolso extends StatelessWidget {
  const CuentaDelReembolso({super.key, required this.reclamo, required this.onCambio});

  final ReclamoModel reclamo;

  /// Para volver a cargar el pedido.
  final VoidCallback onCambio;

  Future<void> _guardar(BuildContext context, DatosDePagoModel cuenta) async {
    final messenger = ScaffoldMessenger.of(context);
    // Se toma antes de esperar: si la persona sale mientras se guarda, el contexto ya no sirve
    final contenedor = ProviderScope.containerOf(context, listen: false);
    await contenedor.read(shippingRepositoryProvider).enviarCuentaDelReembolso(reclamo.id, cuenta);
    messenger
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text('Guardamos tu cuenta. Te avisamos cuando hagamos la transferencia.')));
    if (context.mounted) onCambio();
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: nc.border), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(TextosReclamo.cuentaDelReembolso, style: AppTypography.labelSemiBold(color: nc.textPrimary)),
          const SizedBox(height: 4),
          Text(
            'Solo la ve la administración, para hacerte la transferencia. Cuando te la hagamos, borramos los datos y '
            'guardamos solo los últimos 4 dígitos.',
            style: AppTypography.bodySmall(color: nc.textSecondary),
          ),
          const SizedBox(height: 12),
          DatosDePagoForm(
            inicial: null,
            guardar: (cuenta) => _guardar(context, cuenta),
            etiquetaMedio: '¿Dónde recibes el reembolso?',
            boton: 'Guardar la cuenta',
          ),
        ],
      ),
    );
  }
}
