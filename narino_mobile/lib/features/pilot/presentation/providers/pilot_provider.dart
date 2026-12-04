import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/router/app_router.dart';
import '../../data/pilot_service.dart';
import '../../domain/pilot_questionnaire.dart';
import 'pilot_controller.dart';
import 'pilot_ui_state.dart';

final pilotServiceProvider = Provider<PilotService>((ref) => PilotService());

final pilotControllerProvider = StateNotifierProvider<PilotController, PilotUiState>((ref) {
  return PilotController(ref.read(pilotServiceProvider))..cargar();
});

/// Los textos del consentimiento y del cuestionario: no cambian durante la prueba, así que se piden una vez.
final pilotQuestionnaireProvider = FutureProvider<PilotQuestionnaire>((ref) => ref.read(pilotServiceProvider).cuestionario());

/// Ir a una ruta desde la franja o el diálogo del piloto, que están por encima del navegador de la app.
final pilotNavegarProvider = Provider<void Function(String ruta)>((ref) => (ruta) => ref.read(appRouterProvider).go(ruta));
