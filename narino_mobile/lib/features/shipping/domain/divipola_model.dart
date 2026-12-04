import 'departamento.dart';
import 'municipio.dart';

/// Departamentos y municipios del DANE (`GET /shipping/divipola/`), ordenados por nombre: de aquí salen el
/// departamento y el municipio de una dirección o del origen de los envíos (V-0037).
class DivipolaModel {
  const DivipolaModel(this.departamentos);

  /// Nariño, el departamento que se ofrece primero.
  static const narino = '52';

  final List<Departamento> departamentos;

  factory DivipolaModel.fromJson(Map<String, dynamic> json) => DivipolaModel([
        for (final d in (json['departments'] as List? ?? []).cast<Map<String, dynamic>>())
          Departamento('${d['code']}', '${d['name']}', [
            for (final m in (d['municipalities'] as List? ?? []).cast<Map<String, dynamic>>())
              Municipio('${m['code']}', '${m['name']}'),
          ]),
      ]);

  /// El departamento de un municipio: los dos primeros dígitos de su código.
  Departamento? departamentoDe(String municipio) {
    if (municipio.length < 2) return null;
    final codigo = municipio.substring(0, 2);
    for (final d in departamentos) {
      if (d.codigo == codigo) return d;
    }
    return null;
  }
}
