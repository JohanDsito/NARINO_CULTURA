import 'pilot_task_item.dart';

/// El pago de prueba de Wompi de la T5 (V-0036): no se cobra dinero real.
class PilotTaskPayment {
  const PilotTaskPayment({required this.titulo, this.datos = const [], this.notas = const []});

  final String titulo;
  final List<PilotTaskItem> datos;
  final List<String> notas;

  factory PilotTaskPayment.fromJson(Map<String, dynamic> json) => PilotTaskPayment(
    titulo: (json['title'] ?? '').toString(),
    datos: PilotTaskItem.lista(json['items']),
    notas: [for (final n in json['notes'] is List ? json['notes'] as List : const []) n.toString()],
  );
}
