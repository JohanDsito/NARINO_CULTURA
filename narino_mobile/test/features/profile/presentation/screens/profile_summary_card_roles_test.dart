import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen/profile_summary_card.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/pantalla_movil.dart';

void main() {
  const roles = {
    'artista': 'Artista',
    'gestor': 'Gestor cultural',
    'admin': 'Administrador',
    'comprador': 'Comprador',
    null: 'Visitante',
  };
  for (final r in roles.entries) {
    testWidgets(
        'el perfil de ${r.key ?? 'sin rol'} se presenta como ${r.value}',
        (tester) async {
      pantallaMovil(tester);
      await tester.pumpWidget(covbApp(
        Scaffold(
            body: SingleChildScrollView(
                child: ProfileSummaryCard(
          profile: const ProfileModel(
            id: 'ana',
            userId: 'u',
            nombreArtistico: 'Ana',
            disciplina: 'Pintura',
            seguidores: 0,
            siguiendo: 0,
            esSeguido: false,
            esVerificado: false,
            redesSociales: {},
            totalObras: 0,
            obrasDisponibles: 0,
          ),
          role: r.key,
          favs: 0,
          photoVersion: 0,
        ))),
        theme: AppTheme.light,
      ));
      expect(find.text(r.value), findsOneWidget);
    });
  }
}
