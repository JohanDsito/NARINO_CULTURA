import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/utils/glosario.dart';

import '../../support/docs_md.dart';

/// Tablas del plan de paridad (glosario de estados): una etiqueta por valor,
/// igual en la web y en la app.
void main() {
  // La fuente es docs/GLOSARIO.md, la misma de la web: si cambia una etiqueta allí, esta prueba exige cambiarla aquí.
  final filas = filasDeTablas(
      leerDoc('GLOSARIO.md'), ['Objeto', 'Valor', 'Etiqueta', 'Plural']);
  final tablas = {
    'Obra': Glosario.obra,
    'Subasta': Glosario.subasta,
    'Pedido': Glosario.pedido,
    'Liquidación': Glosario.liquidacion,
    'Rol': Glosario.rol,
    'Recomendación': Glosario.recomendacion,
    'Perfil': Glosario.perfil,
  };

  test('el documento trae las siete tablas y ninguna más', () {
    expect(filas.map((f) => f['Objeto']).toSet(), tablas.keys.toSet());
  });

  for (final MapEntry(key: objeto, value: tabla) in tablas.entries) {
    test('$objeto: los mismos valores, etiquetas y plurales que el documento',
        () {
      final delDoc = filas.where((f) => f['Objeto'] == objeto).toList();
      expect(tabla.keys.toSet(), delDoc.map((f) => f['Valor']).toSet());
      for (final f in delDoc) {
        final e = tabla[f['Valor']]!;
        expect(e.etiqueta, f['Etiqueta'], reason: '$objeto ${f['Valor']}');
        // "—": el rol no tiene plural en el documento
        if (f['Plural'] != '—') {
          expect(e.plural, f['Plural'], reason: '$objeto ${f['Valor']}');
        }
      }
    });
  }

  test('un motivo de recomendación desconocido se muestra como «Recomendado»',
      () {
    expect(Glosario.motivoRecomendacion('CATEGORY'), 'Por tus categorías');
    expect(Glosario.motivoRecomendacion('OTRO'), 'Recomendado');
  });

  test('tipo de perfil: un taller se nombra como taller; uno desconocido, como creador individual', () {
    expect(Glosario.perfilEtiqueta('TALLER'), 'Taller o agrupación');
    expect(Glosario.perfilEtiqueta('individual'), 'Creador individual');
    expect(Glosario.perfilEtiqueta('COLECTIVO'), 'Creador individual');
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

  test('los textos de la cuenta son los del documento y no dicen «token»', () {
    final seccion = leerDoc('GLOSARIO.md').split('## Textos de la cuenta').last;
    final textos = {
      for (final m in RegExp(r'^- `(\w+)`: «(.+)»$', multiLine: true).allMatches(seccion)) m[1]!: m[2]!,
    };
    expect(textos['campoCodigo'], Glosario.campoCodigo);
    expect(textos['codigoObligatorio'], Glosario.codigoObligatorio);
    for (final texto in [Glosario.campoCodigo, Glosario.codigoObligatorio]) {
      expect(texto.toLowerCase(), isNot(contains('token')));
    }
  });

  test('los textos del perfil son los de «Textos del perfil y el contacto» (#512)', () {
    final doc = leerDoc('GLOSARIO.md');
    final seccion = doc.substring(
        doc.indexOf('## Textos del perfil y el contacto'), doc.indexOf('## Textos de la cuenta'));
    final textos = {
      for (final m in RegExp(r'^- `(\w+)`: «(.+)»$', multiLine: true).allMatches(seccion)) m[1]!: m[2]!,
    };
    expect(textos, TextosPerfil.todos);
  });

  test('los textos del pago de subastas son los del documento', () {
    final seccion = leerDoc('GLOSARIO.md')
        .split('## Textos del pago de subastas')
        .last
        .split('\n## ')
        .first;
    final textos = {
      for (final m in RegExp(r'^- `(\w+)`: «(.+)»$', multiLine: true).allMatches(seccion)) m[1]!: m[2]!,
    };
    // La app no administra cuentas: no usa «Pujas bloqueadas», «Habilitar pujas» ni «Pujas habilitadas».
    expect({
      'reglaDePago': Glosario.reglaDePago,
      'pujasBloqueadas': Glosario.pujasBloqueadas,
      'ofertaPorTuPuja': Glosario.ofertaPorTuPuja,
      'noMeInteresa': Glosario.noMeInteresa,
      'rechazarOfertaTitulo': Glosario.rechazarOfertaTitulo,
      'rechazarOfertaTexto': Glosario.rechazarOfertaTexto,
      'ofertaRechazada': Glosario.ofertaRechazada,
    }, {
      for (final clave in [
        'reglaDePago',
        'pujasBloqueadas',
        'ofertaPorTuPuja',
        'noMeInteresa',
        'rechazarOfertaTitulo',
        'rechazarOfertaTexto',
        'ofertaRechazada',
      ])
        clave: textos[clave],
    });
  });

  test('una liquidación con un estado desconocido se muestra como pendiente', () {
    expect(Glosario.liquidacionEtiqueta('PAGADA'), 'Pagada');
    expect(Glosario.liquidacionEtiqueta('OTRO'), 'Pendiente');
  });
}
