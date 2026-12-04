import 'package:flutter_driver/flutter_driver.dart' as driver;
import 'package:integration_test/integration_test_driver.dart';

/// Driver de las pruebas de rendimiento (MO-PE). `flutter test` no admite
/// `--profile`; con `flutter drive --profile` se mide la app compilada como en
/// el teléfono. Por cada `traceAction` guarda en `build/` la línea de tiempo y
/// su resumen (`<clave>.timeline_summary.json`: frames, tiempos de build y de
/// raster, frames perdidos).
Future<void> main() => integrationDriver(
      responseDataCallback: (datos) async {
        if (datos == null) return;
        for (final MapEntry(key: clave, value: traza) in datos.entries) {
          final timeline =
              driver.Timeline.fromJson(traza as Map<String, dynamic>);
          await driver.TimelineSummary.summarize(timeline)
              .writeTimelineToFile(clave, pretty: true, includeSummary: true);
        }
      },
    );
