/**
 * Prueba piloto de Nariño Cultura: cuestionario, monitoreo y formato del participante.
 *
 * Va pegado en una Hoja de cálculo de Google privada del equipo (Extensiones → Apps Script). Ver README.md.
 * - `configurar()` crea el cuestionario (Google Forms), las hojas y la clave de envío.
 * - La consola «Monitoreo del piloto» de la web envía cada sesión a `doPost`.
 * - Cuando hay monitoreo y encuesta del mismo código, se arma el formato del participante solo con esos datos, se
 *   guarda como PDF y se le envía por correo para que lo firme.
 *
 * Datos personales (Ley 1581 de 2012): el nombre, el documento y el correo solo están en la hoja «Encuestas» y en el
 * formato de cada persona. Las hojas que van al Excel de resultados solo llevan el código (P01, P02…).
 */

var HOJAS = {
  monitoreo: 'Monitoreo',
  encuestas: 'Encuestas',
  registro: 'Registro',
  comparativa: 'Cliente y comparativa',
  incidentes: 'Incidentes',
};

var ENCABEZADOS = {
  monitoreo: ['Código', 'Recibido', 'Sesión (JSON)', 'Formato enviado', 'Enlace al formato'],
  encuestas: ['Código', 'Recibida', 'Encuesta (JSON)'],
  registro: (function () {
    var e = ['Código', 'Fecha', 'Perfil', 'Municipio', 'Uso de apps'];
    TAREAS_PILOTO.forEach(function (t) {
      e.push(t.id + ' Resultado', t.id + ' Tiempo (s)', t.id + ' Errores', t.id + ' Ayudas');
    });
    for (var i = 1; i <= 10; i++) e.push('SUS' + i);
    return e.concat(['¿Le sería útil? (Sí/Tal vez/No)', '¿La usaría? (Sí/Tal vez/No)', 'Lo más útil', 'Lo más difícil', 'Comentarios']);
  })(),
  comparativa: ['Código', 'Cliente usado', 'Publicar una obra (min, hoy)', 'Publicar un evento (min, hoy)',
    'Encontrar un músico (min, hoy)', 'Vender y registrar el pago (min, hoy)', 'T5: variante usada',
    'T3: usó la mejora con IA', 'T7: la IA leyó el afiche', 'Fotos autorizadas'],
  incidentes: ['Participante', 'Tarea', 'Módulo', 'Qué pasó', 'Severidad (1-3)'],
};

function propiedades() {
  return PropertiesService.getScriptProperties();
}

function onOpen() {
  SpreadsheetApp.getUi()
    .createMenu('Piloto')
    .addItem('Configurar (una sola vez)', 'configurar')
    .addItem('Ver la clave de envío y el formulario', 'mostrarDatos')
    .addItem('Volver a generar el formato de un código', 'regenerarFormato')
    .addToUi();
}

/** Crea el cuestionario, las hojas, la carpeta de formatos, la clave de envío y el disparador del formulario. */
function configurar() {
  var libro = SpreadsheetApp.getActiveSpreadsheet();
  Object.keys(HOJAS).forEach(function (clave) {
    var hoja = libro.getSheetByName(HOJAS[clave]) || libro.insertSheet(HOJAS[clave]);
    if (hoja.getLastRow() === 0) {
      hoja.appendRow(ENCABEZADOS[clave]);
      hoja.setFrozenRows(1);
    }
  });
  var props = propiedades();
  if (!props.getProperty('CLAVE_ENVIO')) props.setProperty('CLAVE_ENVIO', Utilities.getUuid());
  if (!props.getProperty('CORREO_EQUIPO')) props.setProperty('CORREO_EQUIPO', 'narinocultura@gmail.com');
  if (!props.getProperty('CARPETA_ID')) {
    props.setProperty('CARPETA_ID', DriveApp.createFolder('Piloto Nariño Cultura - formatos (privado)').getId());
  }
  if (!props.getProperty('FORMULARIO_ID')) {
    var formulario = crearFormulario();
    formulario.setDestination(FormApp.DestinationType.SPREADSHEET, libro.getId());
    props.setProperty('FORMULARIO_ID', formulario.getId());
    ScriptApp.newTrigger('alEnviarFormulario').forSpreadsheet(libro).onFormSubmit().create();
  }
  mostrarDatos();
}

function mostrarDatos() {
  var props = propiedades();
  var formulario = FormApp.openById(props.getProperty('FORMULARIO_ID'));
  SpreadsheetApp.getUi().alert(
    'Piloto configurado',
    'Cuestionario para el participante:\n' + formulario.getPublishedUrl() +
      '\n\nClave de envío (va en la consola «Monitoreo del piloto», en «Conexión con la hoja de Google»):\n' +
      props.getProperty('CLAVE_ENVIO') +
      '\n\nFalta publicar la aplicación web: Implementar → Nueva implementación → Aplicación web, ejecutar como «Yo» y ' +
      'acceso «Cualquier usuario». La URL que da va en la consola.',
    SpreadsheetApp.getUi().ButtonSet.OK
  );
}

/** El cuestionario del participante: consentimiento, perfil, comparativa de tiempos, SUS y utilidad. */
function crearFormulario() {
  var f = FormApp.create('Prueba piloto Nariño Cultura - Cuestionario del participante');
  f.setDescription('Gracias por participar. Evaluamos la aplicación, no a usted. Responda con calma; si duda, marque 3.');
  f.setCollectEmail(false);
  f.setLimitOneResponsePerUser(false);

  f.addTextItem().setTitle(PREGUNTAS.codigo).setRequired(true)
    .setValidation(FormApp.createTextValidation().requireTextMatchesPattern('^[Pp][0-9]{2}$')
      .setHelpText('Es el código que le da quien lo acompaña, como P01.').build());
  f.addSectionHeaderItem().setTitle('Consentimiento informado').setHelpText(CONSENTIMIENTO);
  f.addCheckboxItem().setTitle(PREGUNTAS.consentimiento).setRequired(true)
    .setChoiceValues(['Leí el consentimiento y autorizo el tratamiento de mis datos personales']);
  f.addTextItem().setTitle(PREGUNTAS.nombre).setRequired(true);
  f.addTextItem().setTitle(PREGUNTAS.documento).setRequired(true);
  f.addTextItem().setTitle(PREGUNTAS.correo).setRequired(true)
    .setValidation(FormApp.createTextValidation().requireTextIsEmail().build());
  f.addMultipleChoiceItem().setTitle(PREGUNTAS.nombreEnDocumento).setRequired(true).setChoiceValues(['Sí', 'No']);
  f.addMultipleChoiceItem().setTitle(PREGUNTAS.fotos).setRequired(true)
    .setChoiceValues(['Autorizo fotos sin mi cara', 'Autorizo fotos con mi cara', 'No autorizo fotos']);

  f.addPageBreakItem().setTitle('Sobre usted');
  f.addTextItem().setTitle(PREGUNTAS.municipio).setRequired(true);
  f.addMultipleChoiceItem().setTitle(PREGUNTAS.usoApps).setRequired(true).setChoiceValues(['Poco', 'Medio', 'Mucho']);
  f.addSectionHeaderItem().setTitle('Su forma de trabajar hoy')
    .setHelpText('En minutos, lo que tarda hoy sin la plataforma. Deje vacío lo que no hace.');
  [PREGUNTAS.minObra, PREGUNTAS.minEvento, PREGUNTAS.minMusico, PREGUNTAS.minVenta].forEach(function (titulo) {
    f.addTextItem().setTitle(titulo).setValidation(
      FormApp.createTextValidation().requireNumberGreaterThanOrEqualTo(0).setHelpText('Escriba solo el número de minutos.').build()
    );
  });

  f.addPageBreakItem().setTitle('Cuestionario SUS')
    .setHelpText('Pensando en su experiencia de hoy: 1 = totalmente en desacuerdo … 5 = totalmente de acuerdo.');
  ITEMS_SUS.forEach(function (_, i) {
    f.addScaleItem().setTitle(tituloSus(i + 1)).setBounds(1, 5)
      .setLabels('Totalmente en desacuerdo', 'Totalmente de acuerdo').setRequired(true);
  });

  f.addPageBreakItem().setTitle('Utilidad de la plataforma');
  f.addMultipleChoiceItem().setTitle(PREGUNTAS.util).setRequired(true).setChoiceValues(['Sí', 'Tal vez', 'No']);
  f.addParagraphTextItem().setTitle(PREGUNTAS.utilPorque);
  f.addMultipleChoiceItem().setTitle(PREGUNTAS.usaria).setRequired(true).setChoiceValues(['Sí', 'Tal vez', 'No']);
  f.addParagraphTextItem().setTitle(PREGUNTAS.usariaPorque);
  f.addParagraphTextItem().setTitle(PREGUNTAS.masUtil);
  f.addParagraphTextItem().setTitle(PREGUNTAS.masDificil);
  f.addParagraphTextItem().setTitle(PREGUNTAS.comentarios);
  f.setConfirmationMessage('¡Gracias! En unos minutos le llega a su correo su formato para firmar.');
  return f;
}

function respuestaJson(datos) {
  return ContentService.createTextOutput(JSON.stringify(datos)).setMimeType(ContentService.MimeType.JSON);
}

/** La consola de monitoreo envía aquí cada sesión: { clave, sesion }. */
function doPost(e) {
  try {
    var datos = JSON.parse(e.postData.contents);
    if (datos.clave !== propiedades().getProperty('CLAVE_ENVIO')) return respuestaJson({ ok: false, error: 'La clave de envío no es la de la hoja.' });
    var sesion = datos.sesion;
    if (!/^P\d{2}$/.test(sesion.codigo || '')) return respuestaJson({ ok: false, error: 'La sesión no trae un código válido.' });
    guardarPorCodigo(HOJAS.monitoreo, sesion.codigo, [sesion.codigo, new Date(), JSON.stringify(sesion), '', '']);
    intentarFormato(sesion.codigo);
    return respuestaJson({ ok: true });
  } catch (error) {
    return respuestaJson({ ok: false, error: String(error) });
  }
}

/** Disparador del formulario: guarda la encuesta y, si ya está el monitoreo, arma el formato. */
function alEnviarFormulario(e) {
  var encuesta = leerEncuesta(e.namedValues);
  guardarPorCodigo(HOJAS.encuestas, encuesta.codigo, [encuesta.codigo, new Date(), JSON.stringify(encuesta)]);
  intentarFormato(encuesta.codigo);
}

/** Una fila por código: si ya hay una, se reemplaza (la última versión manda). */
function guardarPorCodigo(nombreHoja, codigo, fila) {
  var hoja = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(nombreHoja);
  var codigos = hoja.getRange(1, 1, Math.max(hoja.getLastRow(), 1), 1).getValues();
  for (var i = 1; i < codigos.length; i++) {
    if (codigos[i][0] === codigo) {
      hoja.getRange(i + 1, 1, 1, fila.length).setValues([fila]);
      return i + 1;
    }
  }
  hoja.appendRow(fila);
  return hoja.getLastRow();
}

function leerPorCodigo(nombreHoja, codigo, columnaJson) {
  var hoja = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(nombreHoja);
  var filas = hoja.getDataRange().getValues();
  for (var i = 1; i < filas.length; i++) {
    if (filas[i][0] === codigo) return { fila: i + 1, datos: JSON.parse(filas[i][columnaJson]), enviado: filas[i][3] };
  }
  return null;
}

/** Si ya están el monitoreo y la encuesta del código, llena las hojas del Excel y envía el formato para firmar. */
function intentarFormato(codigo, forzar) {
  var lock = LockService.getScriptLock();
  lock.waitLock(30000);
  try {
    var monitoreo = leerPorCodigo(HOJAS.monitoreo, codigo, 2);
    var encuesta = leerPorCodigo(HOJAS.encuestas, codigo, 2);
    if (faltaParaElFormato(monitoreo && monitoreo.datos, encuesta && encuesta.datos).length) return false;
    if (monitoreo.enviado && !forzar) return false;
    var mon = monitoreo.datos;
    var enc = encuesta.datos;
    guardarPorCodigo(HOJAS.registro, codigo, filaRegistro(mon, enc));
    guardarPorCodigo(HOJAS.comparativa, codigo, filaComparativa(mon, enc));
    reemplazarIncidentes(codigo, filasIncidentes(mon));
    var pdf = crearFormato(mon, enc);
    enviarParaFirmar(enc, pdf);
    var hoja = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(HOJAS.monitoreo);
    hoja.getRange(monitoreo.fila, 4, 1, 2).setValues([[new Date(), pdf.getUrl()]]);
    return true;
  } finally {
    lock.releaseLock();
  }
}

function reemplazarIncidentes(codigo, filas) {
  var hoja = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(HOJAS.incidentes);
  var datos = hoja.getDataRange().getValues();
  for (var i = datos.length - 1; i >= 1; i--) {
    if (datos[i][0] === codigo) hoja.deleteRow(i + 1);
  }
  filas.forEach(function (f) { hoja.appendRow(f); });
}

/** El formato del participante, lleno solo con el monitoreo y la encuesta. Devuelve el PDF guardado en la carpeta. */
function crearFormato(mon, enc) {
  var carpeta = DriveApp.getFolderById(propiedades().getProperty('CARPETA_ID'));
  var doc = DocumentApp.create('Formato del participante ' + mon.codigo);
  var cuerpo = doc.getBody();
  cuerpo.appendParagraph('Prueba piloto Nariño Cultura - Formato del participante').setHeading(DocumentApp.ParagraphHeading.TITLE);
  cuerpo.appendParagraph('Código: ' + mon.codigo + '    Fecha: ' + fechaColombia(mon.inicio) + '    Observador: ' + (mon.observador || '—'));
  cuerpo.appendParagraph('Hora de inicio: ' + horaColombia(mon.inicio) + '    Hora de fin: ' + horaColombia(mon.fin));

  cuerpo.appendParagraph('Consentimiento informado').setHeading(DocumentApp.ParagraphHeading.HEADING2);
  cuerpo.appendParagraph(CONSENTIMIENTO);
  cuerpo.appendParagraph('Nombre: ' + enc.nombre + '    Documento: ' + enc.documento);
  cuerpo.appendParagraph('Autorizo que mi nombre y cargo aparezcan en el documento: ' + enc.nombreEnDocumento);
  cuerpo.appendParagraph('Fotos de la sesión: ' + enc.fotos);

  cuerpo.appendParagraph('Perfil').setHeading(DocumentApp.ParagraphHeading.HEADING2);
  cuerpo.appendParagraph('Perfil: ' + mon.perfil + '    Municipio: ' + enc.municipio + '    Uso de apps en el celular: ' + enc.usoApps);
  cuerpo.appendParagraph('Cliente usado: ' + mon.cliente + '    Variante de T5: ' + (varianteT5(mon) || 'No aplica'));

  cuerpo.appendParagraph('Tareas').setHeading(DocumentApp.ParagraphHeading.HEADING2);
  var filas = [['Tarea', 'Resultado', 'Tiempo (s)', 'Errores', 'Ayudas', 'Qué pasó', 'La plataforma registró']];
  TAREAS_PILOTO.forEach(function (def) {
    var t = tareaDe(mon, def.id);
    if (!t || !t.aplica) {
      filas.push([def.id + ' ' + def.nombre, 'No aplica', '', '', '', '', '']);
      return;
    }
    filas.push([def.id + ' ' + def.nombre, t.resultado, String(t.segundos), String(t.errores), String(t.ayudas), t.nota, t.evidencia || '—']);
  });
  cuerpo.appendTable(filas);
  cuerpo.appendParagraph('Resultado: S completada sin ayuda | A completada con ayuda | N no completada o se acabó el tiempo.');

  cuerpo.appendParagraph('Hoy, sin la plataforma (minutos)').setHeading(DocumentApp.ParagraphHeading.HEADING2);
  cuerpo.appendParagraph('Publicar una obra: ' + (enc.minObra || '—') + '    Publicar un evento: ' + (enc.minEvento || '—') +
    '    Encontrar un músico: ' + (enc.minMusico || '—') + '    Vender una obra y registrar el pago: ' + (enc.minVenta || '—'));

  cuerpo.appendParagraph('Cuestionario SUS').setHeading(DocumentApp.ParagraphHeading.HEADING2);
  var sus = [['N.º', 'Ítem', 'Respuesta (1 a 5)']];
  ITEMS_SUS.forEach(function (item, i) { sus.push([String(i + 1), item, String(enc.sus[i] === null ? '—' : enc.sus[i])]); });
  cuerpo.appendTable(sus);
  var puntaje = calcularSus(enc.sus);
  cuerpo.appendParagraph('Puntaje SUS: ' + (puntaje === null ? 'incompleto' : puntaje + ' (' + interpretarSus(puntaje) + ')'));

  cuerpo.appendParagraph('Utilidad de la plataforma').setHeading(DocumentApp.ParagraphHeading.HEADING2);
  cuerpo.appendParagraph('¿Le sería útil para su actividad? ' + enc.util + '. ' + enc.utilPorque);
  cuerpo.appendParagraph('¿La usaría? ' + enc.usaria + '. ' + enc.usariaPorque);
  cuerpo.appendParagraph('Lo más útil: ' + (enc.masUtil || '—'));
  cuerpo.appendParagraph('Lo más difícil: ' + (enc.masDificil || '—'));
  cuerpo.appendParagraph('Comentarios y sugerencias: ' + (enc.comentarios || '—'));

  cuerpo.appendParagraph('Incidentes observados').setHeading(DocumentApp.ParagraphHeading.HEADING2);
  if (mon.incidentes.length) {
    var inc = [['Tarea', 'Módulo', 'Qué pasó', 'Severidad']];
    mon.incidentes.forEach(function (i) { inc.push([i.tarea, i.modulo, i.quepaso, String(i.severidad)]); });
    cuerpo.appendTable(inc);
  } else {
    cuerpo.appendParagraph('Ninguno.');
  }

  cuerpo.appendParagraph('Firma').setHeading(DocumentApp.ParagraphHeading.HEADING2);
  cuerpo.appendParagraph('Leí este formato, corresponde a mi sesión y autorizo el tratamiento de mis datos como dice el consentimiento.');
  cuerpo.appendParagraph('\nFirma: ______________________________    Fecha: ______________');
  cuerpo.appendParagraph('Generado con el monitoreo de la sesión y las respuestas del participante. El nombre solo figura en este ' +
    'formato; los resultados del estudio usan únicamente el código.').setItalic(true);
  doc.saveAndClose();

  var archivoDoc = DriveApp.getFileById(doc.getId());
  var pdf = carpeta.createFile(archivoDoc.getAs(MimeType.PDF)).setName('Formato del participante ' + mon.codigo + '.pdf');
  archivoDoc.moveTo(carpeta);
  return pdf;
}

function enviarParaFirmar(enc, pdf) {
  MailApp.sendEmail({
    to: enc.correo,
    cc: propiedades().getProperty('CORREO_EQUIPO'),
    subject: 'Su formato de la prueba piloto de Nariño Cultura (' + enc.codigo + ')',
    body:
      'Hola, ' + enc.nombre.split(' ')[0] + ':\n\n' +
      'Gracias por participar en la prueba piloto de Nariño Cultura. Adjuntamos su formato del participante, lleno con lo que ' +
      'registramos en la sesión y lo que usted respondió.\n\n' +
      'Por favor, revíselo y fírmelo: puede imprimirlo y firmarlo a mano, o firmarlo en el celular (por ejemplo, con la opción ' +
      '«Rellenar y firmar» del lector de PDF). Luego responda este correo con el PDF firmado.\n\n' +
      'Si algo no corresponde a su sesión, díganos en la respuesta y lo corregimos.\n\n' +
      'Equipo Nariño Cultura',
    attachments: [pdf.getBlob()],
  });
}

/** Menú: vuelve a generar y enviar el formato de un código (por ejemplo, después de corregir la sesión). */
function regenerarFormato() {
  var ui = SpreadsheetApp.getUi();
  var respuesta = ui.prompt('Volver a generar el formato', 'Código del participante (P01, P02…):', ui.ButtonSet.OK_CANCEL);
  if (respuesta.getSelectedButton() !== ui.Button.OK) return;
  var codigo = respuesta.getResponseText().trim().toUpperCase();
  ui.alert(intentarFormato(codigo, true) ? 'Enviamos de nuevo el formato de ' + codigo + '.' : 'Falta el monitoreo o la encuesta de ' + codigo + '.');
}
