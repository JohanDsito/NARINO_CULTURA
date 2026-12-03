/// Ruta de la política de privacidad. Se abre con o sin sesión (Google Play y el
/// registro necesitan leerla antes de crear la cuenta).
const kRutaPoliticaPrivacidad = '/privacy-policy';

/// Rutas que se ven igual con o sin sesión. No se mezclan con `kPublicRoutes`:
/// esas redirigen a `/home` a quien ya inició sesión.
const kRutasAbiertas = [kRutaPoliticaPrivacidad];

/// Las pantallas de la prueba piloto (#515): el enlace del QR, el consentimiento y el cuestionario. El participante
/// llega sin cuenta y las ve igual después de iniciar sesión con la de prueba.
const kPrefijoPiloto = '/piloto/';

/// Si [ruta] se ve igual con o sin sesión.
bool esRutaAbierta(String ruta) => kRutasAbiertas.contains(ruta) || ruta.startsWith(kPrefijoPiloto);
