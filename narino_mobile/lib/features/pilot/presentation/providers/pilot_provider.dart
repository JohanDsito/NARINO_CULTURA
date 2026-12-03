import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pilot_service.dart';
import 'pilot_controller.dart';
import 'pilot_ui_state.dart';

final pilotServiceProvider = Provider<PilotService>((ref) => PilotService());

final pilotControllerProvider = StateNotifierProvider<PilotController, PilotUiState>((ref) {
  return PilotController(ref.read(pilotServiceProvider))..cargar();
});
