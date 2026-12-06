import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_scaffold.dart';

/// Abre el enlace del correo de verificación (App Link `narinocultura.uk/verify-email?token=…`): verifica la cuenta
/// aquí mismo y lleva al inicio de sesión de la app. Antes el enlace abría la web en el navegador y, al terminar,
/// mandaba al inicio de sesión de la web.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.token});

  /// El código del enlace; vacío si el enlace llegó incompleto.
  final String token;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  /// `null` mientras se verifica; después, si salió bien.
  bool? _ok;
  String _mensaje = '';

  @override
  void initState() {
    super.initState();
    if (widget.token.isEmpty) {
      _ok = false;
      _mensaje = 'Al enlace le falta su código. Ábrelo de nuevo desde el correo.';
    } else {
      _verificar();
    }
  }

  Future<void> _verificar() async {
    try {
      final mensaje =
          await ref.read(authRepositoryProvider).verifyEmail(widget.token);
      _mostrar(true, mensaje);
    } catch (e) {
      _mostrar(false, '$e');
    }
  }

  void _mostrar(bool ok, String mensaje) {
    if (!mounted) return;
    setState(() {
      _ok = ok;
      _mensaje = mensaje;
    });
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final ok = _ok;
    return AuthScaffold(
      kicker: 'Verificación del correo',
      title: switch (ok) {
        null => 'Verificando tu correo',
        true => '¡Correo verificado!',
        false => 'No se pudo verificar',
      },
      logoAccent: ok == false ? nc.tomateA : nc.successA,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ok == null)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(),
              ),
            )
          else ...[
            Center(
              child: NcAccentIcon(
                icon: ok
                    ? Icons.mark_email_read_outlined
                    : Icons.error_outline_rounded,
                accent: ok ? nc.successA : nc.tomateA,
                size: 72,
                glow: true,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _mensaje,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium(color: nc.textSecondary),
            ),
            const SizedBox(height: 24),
            NcPrimaryButton(
              label: 'Ir a iniciar sesión',
              icon: Icons.login_rounded,
              onPressed: () => context.go('/login'),
            ),
          ],
        ],
      ),
    );
  }
}
