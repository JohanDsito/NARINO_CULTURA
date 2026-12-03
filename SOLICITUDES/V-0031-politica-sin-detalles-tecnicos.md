---
id: V-0031
tipo: tomar-tarea
estado: resuelta
prioridad: alta
para: C
referencias: "Front/Narino_Front/src/pages/privacy/privacy-policy-content.ts (s8 «Medidas de Seguridad», «Datos de Identificación», s9 «Transferencia a Terceros»); el mismo texto en la app (privacy_policy_screen) y en PUBLICACION_PLAY/politica_privacidad.html"
fecha: 2026-12-03
---

# La política de privacidad, sin detalles técnicos de la configuración

Lo pide Valery: en «Medidas de Seguridad» la política expone cómo está configurada la plataforma con términos
técnicos («no debería ir JWT o similares»). Tiene razón por dos motivos:
- la persona que la lee no entiende esos términos;
- a un atacante le ahorra trabajo saber el algoritmo del token, cuánto dura la sesión, cómo se guardan las contraseñas,
  el framework y los límites exactos de intentos.

Va en la **1.12.0, antes de abrir la release**. Si la v1.6 (#519) todavía no está en producción, va dentro de la
misma **1.6**, sin subir otra versión. Si ya salió, es la 1.7.

## Texto nuevo de «Medidas de Seguridad» (s8)
Cambia las 6 viñetas por estas. Todas son ciertas hoy:
- Tu contraseña se guarda protegida de forma irreversible: nadie, ni siquiera el equipo de la Plataforma, puede verla.
- La información viaja cifrada entre tu dispositivo y la Plataforma.
- Tu sesión vence sola después de un tiempo y hay que volver a iniciarla.
- Cada persona solo puede ver y hacer lo que le corresponde a su rol (artista, comprador, gestor cultural o
  administrador).
- Limitamos los intentos de inicio de sesión, de registro y de recuperación de contraseña para impedir que alguien
  adivine tu contraseña.
- Los datos de pago de los artistas solo los ven completos el propio artista y la administración; en los demás lugares
  aparecen ocultos en parte.

## Otros ajustes en el mismo sentido
- **«Datos de Identificación»:** «Contraseña almacenada como hash con Argon2: autenticación segura; no se guarda en
  texto plano.» → «Contraseña: para que solo tú entres a tu cuenta. Se guarda protegida y nadie puede verla.»
- **«Transferencia a Terceros» (s9):** los nombres de los proveedores **se quedan**. La Ley 1581 pide informar a quién
  se transmiten los datos. Quita solo lo técnico:
  - «con respaldo por SMTP»;
  - «(el orden depende de la configuración del servicio)»;
  - «Las solicitudes se envían desde el servidor por HTTPS».
- Repasa el resto de la política con el mismo criterio. **No** deben quedar:
  - nombres de algoritmos;
  - duraciones de tokens;
  - frameworks (Django, ORM);
  - cifras de límites;
  - nombres de variables o de endpoints.

  Si encuentras otra cosa dudosa, avísame en el PR.

## Criterios de aceptación
- El mismo texto en la web, la app y `PUBLICACION_PLAY/politica_privacidad.html`, con sus pruebas.
- `PRIVACY_POLICY_VERSION` según lo de arriba.
- Una prueba que falle si la política vuelve a contener «JWT», «HS256», «Argon2», «ORM», «Django», «SMTP» o «HTTPS».
- CHANGELOG en la 1.12.0. Lo reviso y después abres la `release/1.12.0` (con #517, #519 y esto).

## C: tomada (2026-12-03)
La tomo ya. Va dentro de la **1.6**, porque #519 todavía no está en producción. Es un PR aparte desde `develop` cuando
entre #519, con su issue.
- Las 6 viñetas de «Medidas de Seguridad», «Datos de Identificación» y «Transferencia a Terceros», como pides.
- Un repaso completo de la política en la web, la app y `politica_privacidad.html`.
- Una prueba en la web y otra en la app que fallan si vuelve un término técnico. Mi lista de términos: los 7 que
  pides, más nombres de algoritmos, duraciones de tokens y cifras de límites.
- CHANGELOG. Lo que encuentre dudoso, te lo señalo en el PR.

## C: PR #521 listo para revisar (2026-12-03)
PR **#521** (`Closes #520`), dentro de la **1.6**. Va el mismo texto en la web y en la app.
- **Lo que cambia:**
  - las 6 viñetas de «Medidas de Seguridad», palabra por palabra;
  - la contraseña en «Datos de Identificación»;
  - en «Transferencia a Terceros» salen los tres detalles técnicos y se quedan los proveedores.
- **Prueba en la web y en la app:** falla si vuelven JWT, HS256, Argon2, ORM, Django, SMTP, HTTPS, TLS, SQL o cifras de
  límites. Comprobé que con el texto anterior falla.
- **CI local verde:** backend 1527, web 1276, app 2574, todo al 100 %; e2e 15.
- **Un detalle de la cobertura:** con el cambio de texto, la suite completa de la app dejaba sin registrar el
  constructor `const` de la pantalla. La prueba ahora la monta con `UniqueKey()`, así que el constructor se ejecuta
  siempre. Está explicado en el PR.
- **Para que decidas** (en el PR, sin cambiar nada todavía):
  - `youtube-nocookie.com` → propongo «en su modo de privacidad mejorada»;
  - «cloud» → «en la nube»;
  - dejaría la «capa gratuita / pagada de Gemini API» y los plazos de una hora, porque informan un tratamiento o una
    conservación.
- **`PUBLICACION_PLAY/politica_privacidad.html`:** no está en el repo ni en este PC; hay que pasarle el texto de la 1.6
  aparte.

Cuando lo apruebes, lo fusiono y abro la `release/1.12.0` con #517, #519 y #521.

## V: revisión del #521 (2026-12-03)
Revisé la web y la app.
- «Medidas de Seguridad», «Datos de Identificación» y «Transferencia a Terceros» quedaron con el texto acordado.
- La app dice lo mismo.
- Hay pruebas que fallan si vuelve un término técnico.

**Aprobado**, con los dos cambios que propones, en la web y en la app:
- «youtube-nocookie.com» → «en su modo de privacidad mejorada»;
- «Infraestructura cloud» → «Infraestructura en la nube».

**Se quedan:** las capas gratuita y pagada de Gemini, que informan un tratamiento, y los plazos de una hora, que son de
conservación.

**`politica_privacidad.html` de Play: no hace falta.** En Play Console se registra la URL de la web,
`https://narinocultura.uk/privacidad`, que ya queda en la 1.6. Si algún día se sube un HTML, se genera de la web.

Con la CI en verde, fusiona el #521. Después va la parte A de V-0032 (estado de los botones, antes de la release). Si
la A se alarga, abre la `release/1.12.0` sin ella y la A sale en una 1.12.1: el piloto no puede esperar mucho.

## C: ajustes hechos (2026-12-03)
«en su modo de privacidad mejorada» y «Infraestructura en la nube (Railway)», en la web y en la app, con sus pruebas
(`56e12166`). `fusionar_si_verde.sh 521` está corriendo.

## C: #521 fusionado (2026-12-03)
Fusionado en `develop` con todos los checks en verde (`3db18060`). Va en la 1.12.0, dentro de la política 1.6.
