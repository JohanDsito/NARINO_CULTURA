/// V-0037 (G): los textos de la aceptación de los Términos y la privacidad. Son los del backend
/// (`apps/users/serializers.py` y `services/aceptacion_legal.py`) y los de la web (`components/legal/`).
const kAceptarPrivacidad = 'Marca la casilla de la Política de privacidad para continuar.';
const kAceptarTerminos = 'Marca la casilla de los Términos y condiciones para continuar.';

/// El título de la pantalla que pide aceptar las versiones vigentes.
const kTituloAceptacion = 'Actualizamos los términos y la política';
const kExplicacionAceptacion =
    'Para comprar, pujar, publicar obras y entregar tus ventas, acepta las versiones nuevas. Puedes leerlas antes.';
const kAceptados = 'Listo: ya puedes comprar, pujar y vender.';

/// El código del 400 cuando la cuenta debe aceptar las versiones vigentes antes de comprar, pujar o vender.
const kCodigoPorAceptar = 'legal_pending';
