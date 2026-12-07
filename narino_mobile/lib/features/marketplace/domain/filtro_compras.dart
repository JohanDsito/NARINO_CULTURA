/// HU-24: los filtros de «Mis compras» (estado y fechas). Los aplica el backend, igual que en la web.
class FiltroCompras {
  const FiltroCompras({this.estado = 'todos', this.desde, this.hasta});

  /// todos, completado, pendiente, fallido o reembolsado (los estados de [OrderModel.estado]).
  final String estado;

  /// Días de compra, los dos incluidos.
  final DateTime? desde;
  final DateTime? hasta;

  bool get activo => estado != 'todos' || desde != null || hasta != null;
  bool get tieneFechas => desde != null || hasta != null;

  static const _estadoDelBackend = {
    'completado': 'PAGADO',
    'pendiente': 'PENDIENTE',
    'fallido': 'CANCELADO',
    'reembolsado': 'REEMBOLSADO',
  };

  /// Los parámetros de `GET /marketplace/orders/`: solo los filtros que están puestos.
  Map<String, String> comoParametros() => {
        if (_estadoDelBackend[estado] case final status?) 'status': status,
        if (desde case final d?) 'date_from': _dia(d),
        if (hasta case final h?) 'date_to': _dia(h),
      };

  FiltroCompras conEstado(String estado) => FiltroCompras(estado: estado, desde: desde, hasta: hasta);

  FiltroCompras conFechas(DateTime? desde, DateTime? hasta) =>
      FiltroCompras(estado: estado, desde: desde, hasta: hasta);

  static String _dia(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is FiltroCompras && other.estado == estado && other.desde == desde && other.hasta == hasta;

  @override
  int get hashCode => Object.hash(estado, desde, hasta);
}
