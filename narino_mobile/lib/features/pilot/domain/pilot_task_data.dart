import 'pilot_task_item.dart';
import 'pilot_task_link.dart';
import 'pilot_task_page.dart';
import 'pilot_task_payment.dart';

/// «Datos para esta tarea» (V-0036): lo que antes dictaba el observador. Lo arma el backend según el cliente, así la
/// web y la app muestran lo mismo.
class PilotTaskData {
  const PilotTaskData({this.datos = const [], this.notas = const [], this.pago, this.enlaces = const [], this.pagina});

  final List<PilotTaskItem> datos;
  final List<String> notas;
  final PilotTaskPayment? pago;
  final List<PilotTaskLink> enlaces;
  final PilotTaskPage? pagina;

  /// `null` si la tarea no trae datos (T1 y T2) o no vienen como objeto.
  static PilotTaskData? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final pago = json['payment'];
    final pagina = json['page'];
    return PilotTaskData(
      datos: PilotTaskItem.lista(json['items']),
      notas: [for (final n in json['notes'] is List ? json['notes'] as List : const []) n.toString()],
      pago: pago is Map<String, dynamic> ? PilotTaskPayment.fromJson(pago) : null,
      enlaces: [
        for (final e in json['links'] is List ? json['links'] as List : const [])
          if (e is Map<String, dynamic>) PilotTaskLink.fromJson(e),
      ],
      pagina: pagina is Map<String, dynamic> ? PilotTaskPage.fromJson(pagina) : null,
    );
  }
}
