import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/textos_legales.dart';
import '../providers/legal_providers.dart';
import '../widgets/casilla_legal.dart';

/// V-0037 (G): «Actualizamos los términos y la política». Se abre al entrar con una cuenta que no tiene aceptadas las
/// versiones vigentes, y cuando una acción responde `legal_pending`. «Ahora no» deja seguir navegando.
class AceptacionLegalScreen extends ConsumerStatefulWidget {
  const AceptacionLegalScreen({super.key});

  @override
  ConsumerState<AceptacionLegalScreen> createState() => _AceptacionLegalScreenState();
}

class _AceptacionLegalScreenState extends ConsumerState<AceptacionLegalScreen> {
  bool _privacidad = false;
  bool _terminos = false;
  bool _intento = false;
  bool _enviando = false;

  void _salir() => context.canPop() ? context.pop() : context.go('/home');

  void _ahoraNo() {
    ref.read(aplazamientoLegalProvider.notifier).aplazar();
    _salir();
  }

  Future<void> _aceptar() async {
    // Dos toques seguidos mandan una sola aceptación
    if (_enviando) return;
    setState(() => _intento = true);
    if (!_privacidad || !_terminos) return;
    setState(() => _enviando = true);
    final avisos = ScaffoldMessenger.of(context);
    try {
      await ref.read(legalServiceProvider).aceptar();
      if (!mounted) return;
      avisos.showSnackBar(const SnackBar(content: Text(kAceptados)));
      _salir();
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _enviando = false);
      avisos.showSnackBar(SnackBar(content: Text(ApiError.message(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Scaffold(
      appBar: AppBar(title: const Text(kTituloAceptacion)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(kExplicacionAceptacion, style: AppTypography.bodyMedium(color: nc.textSecondary)),
          const SizedBox(height: 16),
          CasillaLegal.privacidad(
            accepted: _privacidad,
            enabled: !_enviando,
            showError: _intento && !_privacidad,
            onChanged: (v) => setState(() => _privacidad = v),
          ),
          if (_intento && !_privacidad) _aviso(nc, kAceptarPrivacidad),
          const SizedBox(height: 10),
          CasillaLegal.terminos(
            accepted: _terminos,
            enabled: !_enviando,
            showError: _intento && !_terminos,
            onChanged: (v) => setState(() => _terminos = v),
          ),
          if (_intento && !_terminos) _aviso(nc, kAceptarTerminos),
          const SizedBox(height: 24),
          NcPrimaryButton(label: 'Aceptar y continuar', loading: _enviando, onPressed: _aceptar),
          const SizedBox(height: 10),
          NcSecondaryButton(label: 'Ahora no', onPressed: _enviando ? null : _ahoraNo),
        ],
      ),
    );
  }

  Widget _aviso(NcColors nc, String texto) => Padding(
        padding: const EdgeInsets.only(top: 6, left: 4),
        child: Text(texto, style: AppTypography.bodySmall(color: nc.tomateA.ink)),
      );
}
