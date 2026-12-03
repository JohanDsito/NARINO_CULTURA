import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/session_expiry.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/auth_state.dart';
import '../../domain/email_no_verificado.dart';
import '../../../pilot/presentation/providers/pilot_provider.dart';
import '../../../pilot/presentation/widgets/pilot_join_dialog.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_fields.dart';
import '../widgets/auth_scaffold.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.destino});

  /// La ruta que se abrió sin sesión (p. ej. un App Link): al entrar se va ahí en vez del inicio.
  final String? destino;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _passwordFocus = FocusNode();

  late final ProviderSubscription<AuthState> _authSub;

  /// Llegó aquí porque la sesión expiró (no porque cerró sesión).
  final bool _sessionExpired = SessionExpiry.consumeMessage();

  @override
  void initState() {
    super.initState();
    // La suscripción se cierra en dispose: el aviso solo llega con la pantalla viva.
    _authSub = ref.listenManual<AuthState>(authProvider, (prev, next) {
      if (next.status == AuthStatus.authenticated) {
        context.go(widget.destino ?? (next.isArtista ? '/artistic-profile' : '/home'));
      }
    });
  }

  @override
  void dispose() {
    _authSub.close();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _clearError() => ref.read(authProvider.notifier).clearError();

  String? _validateEmail(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa tu correo';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v)) {
      return 'Revisa el formato del correo';
    }
    return null;
  }

  /// Reenvía el correo de verificación al correo escrito (login rechazado por correo sin verificar).
  Future<void> _reenviarVerificacion() async {
    final messenger = ScaffoldMessenger.of(context);
    String mensaje;
    try {
      await ref
          .read(authRepositoryProvider)
          .resendVerification(email: _emailCtrl.text.trim());
      mensaje = 'Te reenviamos el correo de verificación.';
    } catch (e) {
      mensaje = e.toString();
    }
    messenger.showSnackBar(SnackBar(content: Text(mensaje)));
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authProvider.notifier).login(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final loading = auth.isLoading;

    return AuthScaffold(
      kicker: 'El alma del Carnaval',
      title: 'Hola de nuevo',
      subtitle: 'Entra para descubrir, comprar y vibrar con la cultura de '
          'Nariño.',
      footer: AuthLink(
        question: '¿Aún no tienes cuenta?',
        actionLabel: 'Regístrate',
        enabled: !loading,
        onTap: () => context.go('/register'),
      ),
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AuthCardTitle('Iniciar sesión'),
              const SizedBox(height: 20),
              if (_sessionExpired && !auth.hasError) ...[
                NcBanner(
                  message: 'Tu sesión expiró. Inicia sesión de nuevo para '
                      'continuar donde ibas.',
                  accent: context.nc.azulA,
                  icon: Icons.lock_clock_outlined,
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                enabled: !loading,
                onChanged: (_) => _clearError(),
                onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                ),
                validator: _validateEmail,
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _passwordCtrl,
                focusNode: _passwordFocus,
                label: 'Contraseña',
                enabled: !loading,
                onChanged: (_) => _clearError(),
                onSubmitted: (_) => _submit(),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Ingresa tu contraseña' : null,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed:
                      loading ? null : () => context.go('/forgot-password'),
                  child: const Text('¿Olvidaste tu contraseña?'),
                ),
              ),
              if (auth.hasError) ...[
                NcBanner.error(context, auth.errorMessage!),
                if (auth.errorCode == EmailNoVerificado.code)
                  TextButton(
                    onPressed: _reenviarVerificacion,
                    child: const Text('Reenviar verificación'),
                  ),
                const SizedBox(height: 14),
              ] else
                const SizedBox(height: 4),
              NcPrimaryButton(
                label: 'Iniciar sesión',
                loading: loading,
                onPressed: _submit,
              ),
              if (!ref.watch(pilotControllerProvider.select((s) => s.activo)))
                TextButton(
                  onPressed: loading ? null : () => PilotJoinDialog.abrir(context),
                  child: const Text('Vengo a la prueba piloto'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
