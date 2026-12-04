import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/telefono.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/auth_state.dart';
import '../../domain/password_rules.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_fields.dart';
import '../widgets/auth_scaffold.dart';
import 'register_screen/register_rol.dart';
import 'register_screen/rol_selector.dart';
import '../../../legal/domain/textos_legales.dart';
import '../../../legal/presentation/widgets/casilla_legal.dart';
import '../../../../core/constants/limites.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _lastNameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  RegisterRol? _rol;
  // V-0037 (G): dos casillas aparte; la autorización de datos (Ley 1581) tiene que ser expresa
  bool _aceptaPrivacidad = false;
  bool _aceptaTerminos = false;
  bool _intentado = false;
  late final ProviderSubscription<AuthState> _authSub;

  @override
  void initState() {
    super.initState();
    _passwordCtrl.addListener(() => setState(() {}));
    // La suscripción se cierra en dispose: el aviso solo llega con la pantalla viva.
    _authSub = ref.listenManual<AuthState>(authProvider, (prev, next) {
      if (next.status == AuthStatus.registrationPending) {
        context.go('/verify-email-pending', extra: _emailCtrl.text.trim());
      }
    });
  }

  @override
  void dispose() {
    _authSub.close();
    _nameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _lastNameFocus.dispose();
    _emailFocus.dispose();
    _phoneFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  /// Al escribir en un campo se limpia solo el error de ese campo.
  void _clearError(String campo) =>
      ref.read(authProvider.notifier).clearFieldError(campo);

  // ─── Validadores ──────────────────────────────────────────────────────────

  /// Nombre y apellido: obligatorios y de 2 caracteres como mínimo, igual que en la web.
  String? _validateNombre(String? value, String que) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa $que';
    if (v.length < 2) return 'Mínimo 2 caracteres';
    return null;
  }

  String? _validateEmail(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa tu correo';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v)) {
      return 'Revisa el formato del correo';
    }
    return null;
  }

  String? _validateConfirm(String? value) {
    if (value == null || value.isEmpty) return 'Repite tu contraseña';
    if (value != _passwordCtrl.text) return 'Las contraseñas no coinciden';
    return null;
  }

  // ─── Envío ────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _intentado = true);
    final formOk = _formKey.currentState!.validate();
    if (!formOk || _rol == null || !_aceptaPrivacidad || !_aceptaTerminos) return;
    await ref.read(authProvider.notifier).register(
          firstName: _nameCtrl.text.trim(),
          lastName: _lastNameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
          role: _rol!.valor,
        );
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final auth = ref.watch(authProvider);
    final loading = auth.isLoading;
    // La regla de clave la dice el servidor: su mensaje va en el campo, no en un aviso general.
    String? errorDe(String campo) => auth.errorFields[campo];
    final errorEnCampo = auth.errorFields.isNotEmpty;
    // Lo que el servidor dice y el formulario no tiene como campo va en el aviso.
    final avisoGeneral =
        errorEnCampo ? auth.errorGeneral : (auth.hasError ? auth.errorMessage : null);

    Widget label(String text) => Text(
          text,
          style: AppTypography.labelSemiBold(color: nc.textPrimary)
              .copyWith(fontSize: 14),
        );

    // Los avisos ocupan siempre el mismo hijo de la columna (un `Padding`,
    // vacío o con texto). Si aparecieran o desaparecieran como hijos nuevos, la
    // columna recrearía todos los campos que quedan entre dos avisos y estos
    // perderían sus mensajes de error en el primer envío.
    Widget aviso(bool visible, String text) => Padding(
          padding: EdgeInsets.only(top: visible ? 8 : 0),
          child: visible
              ? Text(text,
                  style: AppTypography.bodySmall(color: nc.tomateA.ink))
              : const SizedBox.shrink(),
        );

    return AuthScaffold(
      kicker: 'Únete a la fiesta',
      title: 'Crea tu cuenta',
      subtitle: 'Toma menos de un minuto. Luego te enviaremos un correo para '
          'verificarla.',
      logoAccent: nc.naranjaA,
      onBack: () => context.go('/login'),
      footer: AuthLink(
        question: '¿Ya tienes cuenta?',
        actionLabel: 'Iniciar sesión',
        enabled: !loading,
        onTap: () => context.go('/login'),
      ),
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Rol ──
              label('¿Cómo quieres participar?'),
              const SizedBox(height: 12),
              RolSelector(
                selected: _rol,
                enabled: !loading,
                onSelected: (r) => setState(() => _rol = r),
              ),
              aviso(_intentado && _rol == null, 'Elige una opción para continuar'),
              const SizedBox(height: 24),

              // ── Datos ──
              label('Tus datos'),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.givenName],
                enabled: !loading,
                maxLength: Limites.nombres,
                onChanged: (_) => _clearError('first_name'),
                onFieldSubmitted: (_) => _lastNameFocus.requestFocus(),
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                  counterText: '',
                ),
                validator: (v) => _validateNombre(v, 'tu nombre'),
                forceErrorText: errorDe('first_name'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _lastNameCtrl,
                focusNode: _lastNameFocus,
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.familyName],
                enabled: !loading,
                maxLength: Limites.apellidos,
                onChanged: (_) => _clearError('last_name'),
                onFieldSubmitted: (_) => _emailFocus.requestFocus(),
                decoration: const InputDecoration(
                  labelText: 'Apellido',
                  prefixIcon: Icon(Icons.badge_outlined),
                  counterText: '',
                ),
                validator: (v) => _validateNombre(v, 'tu apellido'),
                forceErrorText: errorDe('last_name'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailCtrl,
                focusNode: _emailFocus,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                enabled: !loading,
                maxLength: Limites.correo,
                onChanged: (_) => _clearError('email'),
                onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                  counterText: '',
                ),
                validator: _validateEmail,
                forceErrorText: errorDe('email'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneCtrl,
                focusNode: _phoneFocus,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.telephoneNumber],
                enabled: !loading,
                maxLength: Limites.telefono,
                onChanged: (_) => _clearError('phone'),
                onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                decoration: const InputDecoration(
                  labelText: 'Teléfono (opcional)',
                  prefixIcon: Icon(Icons.phone_outlined),
                  counterText: '',
                ),
                validator: validarTelefono,
                forceErrorText: errorDe('phone'),
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _passwordCtrl,
                focusNode: _passwordFocus,
                label: 'Contraseña',
                enabled: !loading,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                onChanged: (_) => _clearError('password'),
                onSubmitted: (_) => _confirmFocus.requestFocus(),
                validator: PasswordRules.validate,
                forceErrorText: errorDe('password'),
              ),
              const SizedBox(height: 10),
              PasswordHint(password: _passwordCtrl.text),
              const SizedBox(height: 14),
              PasswordField(
                controller: _confirmCtrl,
                focusNode: _confirmFocus,
                label: 'Confirmar contraseña',
                enabled: !loading,
                autofillHints: const [AutofillHints.newPassword],
                onChanged: (_) => _clearError('confirm'),
                onSubmitted: (_) => _submit(),
                validator: _validateConfirm,
              ),
              const SizedBox(height: 20),

              // ── Privacidad y Términos ──
              CasillaLegal.privacidad(
                accepted: _aceptaPrivacidad,
                enabled: !loading,
                showError: _intentado && !_aceptaPrivacidad,
                onChanged: (v) => setState(() => _aceptaPrivacidad = v),
              ),
              aviso(_intentado && !_aceptaPrivacidad, kAceptarPrivacidad),
              const SizedBox(height: 10),
              CasillaLegal.terminos(
                accepted: _aceptaTerminos,
                enabled: !loading,
                showError: _intentado && !_aceptaTerminos,
                onChanged: (v) => setState(() => _aceptaTerminos = v),
              ),
              aviso(_intentado && !_aceptaTerminos, kAceptarTerminos),
              const SizedBox(height: 20),
              if (avisoGeneral != null) ...[
                NcBanner.error(context, avisoGeneral),
                const SizedBox(height: 14),
              ],
              NcPrimaryButton(
                label: 'Crear cuenta',
                loading: loading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
