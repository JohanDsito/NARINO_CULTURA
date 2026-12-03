/**
 * Prueba piloto de Nariño Cultura: cálculos sin servicios de Google (los prueba
 * `Front/Narino_Front/src/pilot/apps-script.test.ts`). Codigo.gs los usa para llenar la hoja y el formato.
 */

var TAREAS_PILOTO = [
  { id: 'T1', nombre: 'Registrarse y verificar la cuenta', maximo: 240 },
  { id: 'T2', nombre: 'Crear el perfil artístico', maximo: 180 },
  { id: 'T3', nombre: 'Publicar una obra con imágenes y mejorar su descripción con IA', maximo: 240 },
  { id: 'T4', nombre: 'Seguir a un artista y buscar un músico en lenguaje natural', maximo: 180 },
  { id: 'T5', nombre: 'Comprar una obra: carrito y pago de prueba', maximo: 180 },
  { id: 'T6', nombre: 'Pujar en una subasta activa', maximo: 120 },
  { id: 'T7', nombre: 'Crear un evento a partir de un afiche (IA) y enviarlo a revisión', maximo: 180 },
];

/** Los 10 ítems del SUS (Brooke, 1996), con la redacción del formato del participante. */
var ITEMS_SUS = [
  'Creo que me gustaría usar esta plataforma con frecuencia.',
  'Encontré la plataforma innecesariamente compleja.',
  'Pensé que la plataforma era fácil de usar.',
  'Creo que necesitaría el apoyo de una persona experta para poder usar esta plataforma.',
  'Encontré que las funciones de esta plataforma estaban bien integradas.',
  'Pensé que había demasiada inconsistencia en esta plataforma.',
  'Imagino que la mayoría de las personas aprenderían a usar esta plataforma muy rápidamente.',
  'Encontré la plataforma muy engorrosa de usar.',
  'Me sentí muy seguro(a) usando la plataforma.',
  'Necesité aprender muchas cosas antes de poder empezar a usar esta plataforma.',
];

/** El consentimiento del formato del participante (resumen del Apéndice B), igual que en papel. */
var CONSENTIMIENTO =
  'Declaro que estudiantes de Ingeniería de Software de la Universidad Cooperativa de Colombia, campus Pasto, ' +
  'desarrollan el trabajo de grado «Nariño Cultura: plataforma integral para la gestión, difusión y ' +
  'comercialización del ecosistema artístico de Nariño». Entiendo que mi participación consiste en usar la ' +
  'aplicación mientras soy observado(a) y responder un cuestionario; que es voluntaria; que puedo retirarme en ' +
  'cualquier momento sin dar razones; que no se graba audio, video ni pantalla; que la plataforma registra, con ' +
  'mi código y la cuenta de prueba, el tiempo, las ayudas y los errores de cada tarea; y que la información se usa ' +
  'únicamente con fines académicos y se guarda con un código, no con mi nombre. Autorizo el tratamiento de mis ' +
  'datos personales conforme a la Ley 1581 de 2012 y sé que puedo conocerlos, rectificarlos, pedir su supresión o ' +
  'revocar esta autorización escribiendo a los estudiantes.';

/** Títulos de las preguntas del cuestionario: Codigo.gs crea el formulario con ellos y lee las respuestas por título. */
var PREGUNTAS = {
  codigo: 'Código del participante (se lo da quien lo acompaña)',
  nombre: 'Nombre completo',
  documento: 'Número de documento',
  correo: 'Correo electrónico (ahí le llega su formato para firmar)',
  consentimiento: 'Consentimiento informado',
  nombreEnDocumento: '¿Autoriza que su nombre y cargo aparezcan en el documento?',
  fotos: 'Fotos de la sesión',
  municipio: 'Municipio donde vive',
  usoApps: '¿Cuánto usa aplicaciones en el celular?',
  minObra: 'Hoy, sin la plataforma, ¿cuántos minutos tarda en publicar una obra?',
  minEvento: 'Hoy, sin la plataforma, ¿cuántos minutos tarda en publicar un evento?',
  minMusico: 'Hoy, sin la plataforma, ¿cuántos minutos tarda en encontrar un músico?',
  minVenta: 'Hoy, sin la plataforma, ¿cuántos minutos tarda en vender una obra y registrar el pago?',
  util: '¿La plataforma le sería útil para su actividad?',
  utilPorque: '¿Por qué le sería útil o no?',
  usaria: '¿La usaría?',
  usariaPorque: '¿Por qué la usaría o no?',
  masUtil: '¿Qué fue lo más útil?',
  masDificil: '¿Qué fue lo más difícil?',
  comentarios: 'Comentarios y sugerencias',
};

function tituloSus(n) {
  return n + '. ' + ITEMS_SUS[n - 1];
}

/** Respuestas de un envío del formulario (`e.namedValues`: título → [valor]) como un objeto con nombres cortos. */
function leerEncuesta(namedValues) {
  function valor(titulo) {
    var v = namedValues[titulo];
    return v && v.length ? String(v[0]).trim() : '';
  }
  var encuesta = {};
  Object.keys(PREGUNTAS).forEach(function (clave) {
    encuesta[clave] = valor(PREGUNTAS[clave]);
  });
  encuesta.codigo = encuesta.codigo.toUpperCase();
  encuesta.sus = ITEMS_SUS.map(function (_, i) {
    var n = parseInt(valor(tituloSus(i + 1)), 10);
    return n >= 1 && n <= 5 ? n : null;
  });
  return encuesta;
}

/** Puntaje SUS: ((suma de impares − 5) + (25 − suma de pares)) × 2,5. `null` si falta algún ítem. */
function calcularSus(respuestas) {
  if (!respuestas || respuestas.length !== 10 || respuestas.some(function (r) { return r === null; })) return null;
  var impares = 0;
  var pares = 0;
  respuestas.forEach(function (r, i) {
    if (i % 2 === 0) impares += r - 1;
    else pares += 5 - r;
  });
  return (impares + pares) * 2.5;
}

/** Interpretación de Bangor, como en la hoja Calculo del Excel. */
function interpretarSus(puntaje) {
  if (puntaje === null) return '';
  if (puntaje < 50) return 'No aceptable';
  if (puntaje < 70) return 'Marginal';
  return 'Aceptable';
}

/** Hora de Colombia (UTC−5, sin horario de verano) de un instante ISO: «14:05». */
function horaColombia(iso) {
  if (!iso) return '';
  return new Date(Date.parse(iso) - 5 * 3600 * 1000).toISOString().slice(11, 16);
}

function fechaColombia(iso) {
  if (!iso) return '';
  return new Date(Date.parse(iso) - 5 * 3600 * 1000).toISOString().slice(0, 10);
}

function tareaDe(monitoreo, id) {
  return monitoreo.tareas.filter(function (t) { return t.id === id; })[0];
}

/** Variante de la T5 que se marca en el formato: si la plataforma confirmó la orden pagada, fue el pago de prueba. */
function varianteT5(monitoreo) {
  var t5 = tareaDe(monitoreo, 'T5');
  if (!t5 || !t5.aplica) return '';
  return t5.verificado ? 'Pago de prueba' : 'Hasta la pantalla de pago, sin pagar';
}

function siNo(valor) {
  if (valor === true) return 'Sí';
  if (valor === false) return 'No';
  return '';
}

/** Fila de la hoja «Registro» de Resultados_piloto.xlsx, con sus mismas columnas y en su orden. Sin nombre. */
function filaRegistro(monitoreo, encuesta) {
  var fila = [monitoreo.codigo, fechaColombia(monitoreo.inicio), monitoreo.perfil, encuesta.municipio, encuesta.usoApps];
  TAREAS_PILOTO.forEach(function (def) {
    var t = tareaDe(monitoreo, def.id);
    if (!t || !t.aplica) fila.push('', '', '', '');
    else fila.push(t.resultado, t.segundos, t.errores, t.ayudas);
  });
  encuesta.sus.forEach(function (r) { fila.push(r === null ? '' : r); });
  fila.push(encuesta.util, encuesta.usaria, encuesta.masUtil, encuesta.masDificil, encuesta.comentarios);
  return fila;
}

function minutos(valor) {
  var n = parseFloat(String(valor).replace(',', '.'));
  return isNaN(n) ? '' : n;
}

/** Fila de la hoja «Cliente y comparativa» del Excel. */
function filaComparativa(monitoreo, encuesta) {
  var t3 = tareaDe(monitoreo, 'T3');
  var t7 = tareaDe(monitoreo, 'T7');
  return [
    monitoreo.codigo,
    monitoreo.cliente,
    minutos(encuesta.minObra),
    minutos(encuesta.minEvento),
    minutos(encuesta.minMusico),
    minutos(encuesta.minVenta),
    varianteT5(monitoreo),
    t3 && t3.aplica ? siNo(/usó la mejora con IA/.test(t3.evidencia || '')) : '',
    t7 && t7.aplica ? siNo(t7.verificado) : '',
    encuesta.fotos,
  ];
}

/** Filas de la hoja «Incidentes» del Excel. */
function filasIncidentes(monitoreo) {
  return monitoreo.incidentes.map(function (i) {
    return [monitoreo.codigo, i.tarea, i.modulo, i.quepaso, i.severidad];
  });
}

/** Lo que el monitoreo no trae y la encuesta sí: si falta algo, el formato no se genera todavía. */
function faltaParaElFormato(monitoreo, encuesta) {
  var falta = [];
  if (!monitoreo) falta.push('el monitoreo de la sesión');
  if (!encuesta) falta.push('la encuesta del participante');
  if (encuesta && !/@/.test(encuesta.correo)) falta.push('el correo del participante');
  return falta;
}
