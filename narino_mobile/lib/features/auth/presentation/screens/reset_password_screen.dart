import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/campo_invalido.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/password_rules.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_fields.dart';
import '../widgets/auth_scaffold.dart';
import 'reset_password_screen/reset_password_done.dart';

/// "Tengo un código": restablece la clave con el código (token) que llega en el
/// correo de recuperación (`POST auth/password-reset/confirm/`).
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  bool _loading = false;
  bool _done = false;
  // Mensajes del servidor: el del código y el de la regla de clave van en su campo.
  String? _errorCodigo;
  String? _errorClave;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).confirmPasswordReset(
            token: _codeCtrl.text.trim(),
            newPassword: _passwordCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _done = true;
        _loading = false;
      });
    } on CampoInvalido catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (e.campo == 'new_password') {
          _errorClave = e.mensaje;
        } else {
          _errorCodigo = e.mensaje;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return AuthScaffold(
      kicker: 'Recupera tu acceso',
      title: _done ? 'Contraseña lista' : 'Tengo un código',
      subtitle: _done
          ? null
          : 'Pega el código del correo y elige tu contraseña nueva.',
      logoAccent: nc.oroA,
      onBack: () => context.go('/forgot-password'),
      child: AnimatedSwitcher(
        duration: reduce ? Duration.zero : const Duration(milliseconds: 300),
        child: _done
            ? ResetPasswordDone(onLogin: () => context.go('/login'))
            : _form(),
      ),
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: Column(
        key: const ValueKey('form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _codeCtrl,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            enabled: !_loading,
            forceErrorText: _errorCodigo,
            onChanged: (_) => setState(() => _errorCodigo = null),
            decoration: const InputDecoration(
              labelText: Glosario.campoCodigo,
              prefixIcon: Icon(Icons.pin_outlined),
            ),
            onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? Glosario.codigoObligatorio : null,
          ),
          const SizedBox(height: 14),
          PasswordField(
            controller: _passwordCtrl,
            focusNode: _passwordFocus,
            label: 'Contraseña nueva',
            enabled: !_loading,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            onChanged: (_) => setState(() => _errorClave = null),
            onSubmitted: (_) => _confirmFocus.requestFocus(),
            validator: PasswordRules.validate,
            forceErrorText: _errorClave,
          ),
          const SizedBox(height: 10),
          PasswordHint(password: _passwordCtrl.text),
          const SizedBox(height: 14),
          PasswordField(
            controller: _confirmCtrl,
            focusNode: _confirmFocus,
            label: 'Repite la contraseña nueva',
            enabled: !_loading,
            autofillHints: const [AutofillHints.newPassword],
            onSubmitted: (_) => _submit(),
            validator: (v) => v != _passwordCtrl.text
                ? 'Las contraseñas no coinciden'
                : null,
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            NcBanner.error(context, _error!),
            const SizedBox(height: 14),
          ],
          NcPrimaryButton(
            label: 'Cambiar contraseña',
            icon: Icons.check_rounded,
            loading: _loading,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
