/// Ruta de la política de privacidad. Se abre con o sin sesión (Google Play y el
/// registro necesitan leerla antes de crear la cuenta).
const kRutaPoliticaPrivacidad = '/privacy-policy';

/// Rutas que se ven igual con o sin sesión. No se mezclan con `kPublicRoutes`:
/// esas redirigen a `/home` a quien ya inició sesión.
const kRutasAbiertas = [kRutaPoliticaPrivacidad];
