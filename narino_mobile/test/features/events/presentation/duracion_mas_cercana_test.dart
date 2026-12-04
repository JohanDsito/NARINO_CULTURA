import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/events/presentation/screens/publish_event_screen/evento_afiche_section.dart';

void main() {
  test('elige la duración ofrecida más parecida', () {
    expect(duracionMasCercana(const Duration(minutes: 10)),
        const Duration(hours: 1));
    expect(duracionMasCercana(const Duration(minutes: 100)),
        const Duration(hours: 2));
    expect(duracionMasCercana(const Duration(hours: 3, minutes: 10)),
        const Duration(hours: 3));
    expect(duracionMasCercana(const Duration(hours: 6)),
        const Duration(hours: 5));
    expect(duracionMasCercana(const Duration(days: 2)),
        const Duration(hours: 10));
  });
}
