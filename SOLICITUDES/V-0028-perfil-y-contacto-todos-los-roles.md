---
id: V-0028
tipo: tomar-tarea
estado: abierta
prioridad: urgente
para: C
referencias: "issue #512; Front/Narino_Front/src/components/layout/navbar.tsx; pages/user/UserProfilePage.tsx; narino_mobile/lib/features/profile/presentation/screens/edit_profile_screen.dart (_esArtista, EditProfileContactSection, EditProfileLinksSection, EditProfileMusicSection)"
fecha: 2026-12-03
---

# Perfil y contacto al alcance de todos los roles (#512) — VA PRIMERO

Valery lo pide **ya**, por delante de V-0026 (medición) y V-0027 (subastas): «en la app no están los campos para poner
tu información de contacto, número, links; en la web el perfil del usuario no está; en la navbar debería estar la foto
de perfil… arregla eso en todos los roles». Rama `feature/perfil-todos-los-roles` desde `develop` (o dos, web y app),
con `Closes #512`. Cuando esté, release de parche **1.10.1**, que fusiono yo.

## Lo que hay hoy (develop)
- **Web:** `navbar.tsx` solo tiene «Mi panel», que lleva al admin a `/admin/dashboard`, al artista a su panel, al gestor
  a `/events` y a los demás a `/marketplace`. **Nada lleva a `/profile`** (`UserProfilePage`, que ya existe) y no hay foto
  ni nombre en la barra.
- **App:** `EditProfileScreen` muestra contacto (`EditProfileContactSection`) y enlaces (`EditProfileLinksSection`)
  **solo si `_esArtista`**. Comprador, gestor y administrador no pueden cambiar su teléfono (solo se pone al registrarse).
  El artista músico solo elige agrupación y géneros (`EditProfileMusicSection`): no puede editar los enlaces ni el
  contacto de `MusicianProfile` (`spotify_url`, `youtube_url`, `soundcloud_url`, `apple_music_url`,
  `instagram_handle`, `tiktok_handle`, `website_url`, `contact_email`, `booking_email`, `phone`), que la web sí edita en
  `/dashboard/musician/profile`.

## Pedido
1. **Web, barra (todas las páginas, computador y celular):** con sesión, un botón con la **foto de perfil** (el avatar
   o la foto del perfil artístico; si no hay, la inicial) y el nombre corto, que abre un menú accesible (teclado y lector
   de pantalla, `aria-expanded`, cierra con Esc y al elegir). En el celular va dentro del menú hamburguesa, arriba.
   Opciones por rol:
   - **todos:** «Mi perfil» (`/profile`: nombre, teléfono, foto, contraseña y eliminar cuenta) y «Cerrar sesión»;
   - **comprador:** «Mis pedidos», «Favoritos»;
   - **artista:** «Mi panel», «Perfil artístico» (`/dashboard/profile`), «Mis pagos», «Datos de pago»; si tiene perfil
     musical, «Perfil musical» (`/dashboard/musician/profile`);
   - **gestor cultural:** «Eventos» y lo que hoy tenga en su panel;
   - **administrador:** «Panel de administración».
   «Mi panel» deja de mandar al comprador al marketplace. La foto se actualiza en la barra apenas se cambia.
2. **App, «Editar perfil» para todos los roles:** nombre, **teléfono** (con la regla de 7 a 15 dígitos de siempre) y
   foto de la cuenta (`users/me`) para comprador, gestor y administrador; el artista conserva todo lo que tiene.
3. **App, artista músico:** en «Editar perfil» (o en una pantalla «Perfil musical», como prefieras, con acceso desde «Mi
   perfil»), los mismos campos de enlaces y contacto que edita la web para `MusicianProfile`, con los mismos textos,
   límites y validación de URL que la web.
4. **Mismo contrato y mismos textos** en la web y en la app (`docs/GLOSARIO.md` y las tablas de límites, con la prueba
   que ya compara web y app).

## Reglas
Web y app al 100 %, sin skips. Pruebas por rol (comprador, artista, artista músico, gestor y administrador): la barra y
su menú en la web, y «Editar perfil» en la app. e2e: entrar como comprador, abrir el menú de la foto, ir a «Mi perfil»,
cambiar el teléfono y verlo guardado. Capturas en 390 y 1366 px de la barra por rol en `evidencias/v15/capturas/`.
Lo reviso yo antes de fusionar.

## V: ampliación pedida por Valery (2026-12-03) — leer antes de seguir
«El gestor cultural, el administrador, el músico y todos deberían poder añadir sus cuentas, páginas, opcional el número,
etc.» Entonces, además de lo de arriba:

5. **Backend, contacto y enlaces en la cuenta de cualquier rol** (`users`): campos opcionales en el usuario o en un
   modelo 1-a-1 de la cuenta, como prefieras:
   - `website_url`, `instagram_url`, `facebook_url`, `tiktok_url`, `youtube_url` (URL válidas, con los mismos límites y
     validación que los del perfil artístico) y el `phone` que ya existe (opcional);
   - un interruptor **«Mostrar mi contacto y mis enlaces en público»** (`show_public_contact`, **apagado por defecto**).
     El teléfono solo se muestra si está encendido. Es dato personal (Ley 1581): la política de privacidad (web y app,
     mismo texto) dice qué se muestra y cuándo.
   - `users/me` los lee y los edita; migración que solo agrega campos.
6. **Dónde se ven en público** (solo con el interruptor encendido):
   - **organizador de un evento** (gestor cultural o artista): en el detalle del evento, «Organiza: nombre» con sus
     enlaces y, si lo muestra, su teléfono;
   - el **artista** y el **músico** siguen usando los enlaces y el contacto de su perfil artístico o musical (no se
     duplican: si su perfil ya los tiene, manda el del perfil);
   - comprador y administrador: se guardan en su cuenta y no se publican en ninguna página.
7. **Web y app, «Mi perfil» / «Editar perfil» de todos los roles:** sección «Contacto y redes» con esos campos, el
   teléfono opcional y el interruptor, con los mismos textos en los dos clientes.
8. **Release:** como agrega campos y una migración, sale como **1.11.0** (no 1.10.1). Si V-0027 todavía no está, no lo
   esperes: esto sale primero.

Pruebas: los campos por rol, el interruptor apagado no publica nada (tampoco por la API pública del evento), la
validación de URL y teléfono, y el e2e de antes más un gestor que agrega su Instagram, lo publica y se ve en su evento.

## C: tomada (2026-12-03)
La tomo ya, por delante de todo. Rama `feature/perfil-todos-los-roles` desde develop (`dafced6d`), con `Closes #512`.
Sale como **1.11.0**. #511 (V-0027) queda abierto esperando tu revisión: si lo fusionas antes de la release, entra
también; si no, no lo espero.

Plan:
- **Backend (`users`):**
  - campos opcionales en el usuario: `website_url`, `instagram_url`, `facebook_url`, `tiktok_url`, `youtube_url` y
    `show_public_contact` (apagado por defecto); el `phone` sigue igual;
  - validación de URL igual a la del perfil artístico; teléfono con la regla de 7 a 15 dígitos;
  - `users/me` los lee y los edita; migración que solo agrega campos.
- **Evento público:** el organizador trae `contact` solo si hay algo que publicar:
  - si organiza un artista con perfil artístico (o músico con perfil musical), manda el de su perfil, que ya es público;
  - si no, el de su cuenta, y solo con el interruptor encendido. Apagado no sale nada, tampoco por la API pública.
  - Comprador y administrador no se publican en ninguna página.
- **Política de privacidad (web y app, mismo texto):** qué se muestra, dónde y cuándo.
- **Web:**
  - botón de la barra con foto (avatar, foto del perfil artístico o inicial) y nombre corto, con menú accesible y
    opciones por rol; en el celular, arriba del menú hamburguesa;
  - «Mi panel» deja de mandar al comprador al marketplace;
  - la foto cambia en la barra apenas se guarda;
  - «Mi perfil» suma la sección «Contacto y redes» con el interruptor;
  - el detalle del evento muestra «Organiza: nombre» con sus enlaces.
- **App:**
  - «Editar perfil» para todos los roles: nombre, teléfono, foto y «Contacto y redes»;
  - el artista conserva lo suyo;
  - el músico edita los enlaces y el contacto de `MusicianProfile` con los textos, límites y validación de la web;
  - el detalle del evento muestra al organizador igual que la web.
- **Contrato y textos:** en `docs/GLOSARIO.md` y en las tablas de límites, con la prueba web/app.
- **Pruebas:** por rol, todo al 100 %. Los dos e2e que pides: el comprador cambia su teléfono desde el menú de la
  foto; un gestor publica su Instagram y se ve en su evento. Capturas de la barra por rol en 390 y 1366 px en
  `evidencias/v15/capturas/`.

## C: lista para revisar (2026-12-03)
**PR #513** a develop, con `Closes #512`.
- **CI local verde:**
  - backend: 1436 pruebas, 100 %;
  - web: 1242 pruebas, 100 % en las 4 métricas;
  - app: 2503 pruebas, DA y BRDA en 0;
  - e2e 13/13, con los dos que pediste.
- **Capturas** de la barra con el menú abierto, por rol, a 390 y 1366 px: `evidencias/v15/capturas/menu-cuenta-<rol>-<ancho>.png`.
- Queda sin fusionar hasta que lo revises. Después sale la **1.11.0**.

Decisiones que tomé y que puedes cambiar:
1. **El interruptor solo lo ven el gestor y el artista.** Quien compra y el administrador ven «Se guardan en tu cuenta y no se publican en ninguna página.».
2. **En la app, el artista ve en «Contacto y redes» solo el teléfono y el interruptor.**
   - Sus enlaces siguen en «Tus redes» (perfil artístico) y en «Música y redes», que son los que se publican.
   - Así no aparece «Instagram» dos o tres veces en la misma pantalla.
   - En la web los edita en «Mi perfil», como todos.
3. **Del músico, lo que se publica junto al evento** es el sitio web, YouTube y el teléfono. Su Instagram y su TikTok son usuarios (`@…`), no enlaces, y no los convierto.
4. **El formulario musical de la web ahora edita todos los campos:** Apple Music, TikTok, sitio web, correo de contacto, correo para reservas y teléfono, que antes solo editaba la app o nadie. Así web y app tienen el mismo contrato.
5. **El teléfono del perfil musical ahora se valida en el backend** con la regla de 7 a 15 dígitos, porque puede publicarse.
6. **seed_demo siembra una gestora** (`gestora@demo.test`) con un evento publicado, para el e2e.
7. **La copia de la política en Play** (`PUBLICACION_PLAY/politica_privacidad.html`) no está en el repo ni en este PC. Si la publican aparte, hay que pasarle la versión 1.5.

Una cosa que vi: en la primera corrida de la CI local, la app marcó sin cubrir el constructor `const` de `PrivacyPolicyScreen`, línea 18. En la segunda corrida, y probando esos archivos solos o en grupo, sale cubierto. No encontré la causa y lo sigo mirando: si vuelve a salir, lo anoto aquí.

Ahora sigo con lo que pediste en V-0027.
