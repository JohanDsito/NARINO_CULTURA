const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', //
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

/// «30 de noviembre de 2026», como en la web.
String fechaDePago(DateTime d) => '${d.day} de ${_meses[d.month - 1]} de ${d.year}';

/// «11 de diciembre», como `dia` de la web (plazos y fechas de la entrega).
String diaYMes(DateTime d) => '${d.day} de ${_meses[d.month - 1]}';
