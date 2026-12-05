import 'package:flutter/foundation.dart';

/// V-0037 (G): cambia cada vez que una acción responde `legal_pending`. La app lo escucha para abrir «Actualizamos
/// los términos y la política».
final avisoPorAceptar = ValueNotifier<int>(0);
