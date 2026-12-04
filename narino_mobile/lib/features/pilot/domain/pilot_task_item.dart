/// Un par etiqueta y valor de «Datos para esta tarea» (V-0036), como «Género: Salsa».
class PilotTaskItem {
  const PilotTaskItem({required this.etiqueta, required this.valor});

  final String etiqueta;
  final String valor;

  factory PilotTaskItem.fromJson(Map<String, dynamic> json) =>
      PilotTaskItem(etiqueta: (json['label'] ?? '').toString(), valor: (json['value'] ?? '').toString());

  /// Los pares de una lista del JSON; lo que no es un objeto se ignora.
  static List<PilotTaskItem> lista(Object? json) => [
    for (final e in json is List ? json : const [])
      if (e is Map<String, dynamic>) PilotTaskItem.fromJson(e),
  ];
}
