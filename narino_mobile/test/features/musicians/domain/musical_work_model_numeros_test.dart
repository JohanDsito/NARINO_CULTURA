import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/musicians/domain/musical_work_model.dart';

void main() {
  test('una obra musical acepta año y duración decimales o en texto', () {
    final obra =
        MusicalWorkModel.fromJson({'year': 2020.0, 'duration_seconds': '185'});
    expect(obra.year, 2020);
    expect(obra.durationSeconds, 185);
  });
}
