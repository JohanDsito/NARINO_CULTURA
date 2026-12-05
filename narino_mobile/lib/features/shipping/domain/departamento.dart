import 'municipio.dart';

/// Un departamento de la DIVIPOLA (DANE), con sus municipios.
class Departamento {
  const Departamento(this.codigo, this.nombre, this.municipios);

  final String codigo;
  final String nombre;
  final List<Municipio> municipios;
}
