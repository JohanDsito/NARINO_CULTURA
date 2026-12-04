/// Respuesta simulada de [CobdHttpAdapter].
class CobdRespuesta {
  const CobdRespuesta(this.status, [this.body]);

  final int status;
  final Object? body;
}
