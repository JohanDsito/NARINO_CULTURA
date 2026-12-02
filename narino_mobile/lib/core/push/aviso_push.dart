/// Un aviso que llegó al celular como notificación push: su título y texto, y los datos para abrir su destino
/// (los mismos `data` del aviso de la bandeja, más `notification_id` y `type`).
class AvisoPush {
  const AvisoPush({this.titulo, this.texto, this.datos = const {}});

  final String? titulo;
  final String? texto;
  final Map<String, dynamic> datos;
}
