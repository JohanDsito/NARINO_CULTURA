/// Ruta de la política de privacidad. Se abre con o sin sesión (Google Play y el
/// registro necesitan leerla antes de crear la cuenta).
const kRutaPoliticaPrivacidad = '/privacy-policy';

/// Los Términos y condiciones (V-0037, G). Como la política, se leen con o sin sesión.
const kRutaTerminos = '/terminos';

/// «Actualizamos los términos y la política» (V-0037, G): solo con sesión.
const kRutaAceptacionLegal = '/aceptar-terminos';

/// El enlace del correo de verificación (App Link): verifica la cuenta con o sin sesión abierta.
const kRutaVerificarCorreo = '/verify-email';

/// Rutas que se ven igual con o sin sesión. No se mezclan con `kPublicRoutes`:
/// esas redirigen a `/home` a quien ya inició sesión.
const kRutasAbiertas = [kRutaPoliticaPrivacidad, kRutaTerminos, kRutaVerificarCorreo];

/// Las pantallas de la prueba piloto (#515): el enlace del QR, el consentimiento y el cuestionario. El participante
/// llega sin cuenta y las ve igual después de iniciar sesión con la de prueba.
const kPrefijoPiloto = '/piloto/';

/// Si [ruta] se ve igual con o sin sesión.
bool esRutaAbierta(String ruta) => kRutasAbiertas.contains(ruta) || ruta.startsWith(kPrefijoPiloto);
