import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/utils/glosario.dart';

/// Tablas del plan de paridad (glosario de estados): una etiqueta por valor,
/// igual en la web y en la app.
void main() {
  void verifica(Map<String, EtiquetaGlosario> tabla,
      Map<String, (String, String)> esperado) {
    expect(tabla.keys.toSet(), esperado.keys.toSet());
    esperado.forEach((valor, e) {
      expect(tabla[valor]!.etiqueta, e.$1, reason: valor);
      expect(tabla[valor]!.plural, e.$2, reason: valor);
    });
  }

  test('obra', () {
    verifica(Glosario.obra, {
      'DISPONIBLE': ('Disponible', 'Disponibles'),
      'EN_SUBASTA': ('En subasta', 'En subasta'),
      'VENDIDA': ('Vendida', 'Vendidas'),
      'INACTIVA': ('Inactiva', 'Inactivas'),
    });
  });

  test('subasta', () {
    verifica(Glosario.subasta, {
      'PENDIENTE': ('En revisión', 'En revisión'),
      'ACTIVA': ('En curso', 'En curso'),
      'CERRADA': ('Finalizada', 'Finalizadas'),
      'CANCELADA': ('Cancelada', 'Canceladas'),
    });
  });

  test('pedido', () {
    verifica(Glosario.pedido, {
      'PENDIENTE': ('Pendiente', 'Pendientes'),
      'PAGADO': ('Pagado', 'Pagados'),
      'CANCELADO': ('Cancelado', 'Cancelados'),
      'REEMBOLSADO': ('Reembolsado', 'Reembolsados'),
    });
  });

  test('rol', () {
    expect(Glosario.rol.keys.toSet(),
        {'ARTISTA', 'COMPRADOR', 'GESTOR_CULTURAL', 'ADMINISTRADOR'});
    expect(Glosario.rol['ARTISTA']!.etiqueta, 'Artista');
    expect(Glosario.rol['COMPRADOR']!.etiqueta, 'Comprador');
    expect(Glosario.rol['GESTOR_CULTURAL']!.etiqueta, 'Gestor cultural');
    expect(Glosario.rol['ADMINISTRADOR']!.etiqueta, 'Administrador');
  });

  test('los estados internos de la app se traducen sin tocar su valor', () {
    expect(Glosario.pedidoValor('completado'), 'PAGADO');
    expect(Glosario.pedidoValor('fallido'), 'CANCELADO');
    expect(Glosario.pedidoValor('reembolsado'), 'REEMBOLSADO');
    expect(Glosario.pedidoEtiqueta('completado'), 'Pagado');
    expect(Glosario.pedidoEtiqueta('fallido'), 'Cancelado');
    expect(Glosario.pedidoEtiqueta('pendiente'), 'Pendiente');
    expect(Glosario.pedidoEtiqueta('reembolsado'), 'Reembolsado');
    expect(Glosario.pedidoEtiqueta('raro'), 'Pendiente');
    expect(Glosario.pedidoPlural('completado'), 'Pagados');
    expect(Glosario.rolValor('gestor'), 'GESTOR_CULTURAL');
    expect(Glosario.rolValor('admin'), 'ADMINISTRADOR');
    expect(Glosario.rolValor('artista'), 'ARTISTA');
    expect(Glosario.rolEtiqueta('admin'), 'Administrador');
    expect(Glosario.rolEtiqueta('comprador'), 'Comprador');
    expect(Glosario.rolEtiqueta('gestor'), 'Gestor cultural');
    expect(Glosario.rolEtiqueta(null), 'Visitante');
    expect(Glosario.rolEtiqueta('otro'), 'Visitante');
  });

  test('etiquetas de obra y subasta, con respaldo para valores desconocidos',
      () {
    expect(Glosario.obraEtiqueta('en_subasta'), 'En subasta');
    expect(Glosario.obraEtiqueta('vendida'), 'Vendida');
    expect(Glosario.obraEtiqueta('x'), 'Disponible');
    expect(Glosario.obraPlural('vendida'), 'Vendidas');
    expect(Glosario.obraPlural('x'), 'Disponibles');
    expect(Glosario.subastaEtiqueta('activa'), 'En curso');
    expect(Glosario.subastaEtiqueta('cerrada'), 'Finalizada');
    expect(Glosario.subastaEtiqueta('x'), 'En revisión');
    expect(Glosario.subastaPlural('cerrada'), 'Finalizadas');
    expect(Glosario.subastaPlural('x'), 'En revisión');
  });
}
