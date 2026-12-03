---
id: V-0030
tipo: tomar-tarea
estado: en-curso
prioridad: alta
para: C
referencias: "apps/users/public_contact.py (PUBLISHING_ROLES, ACCOUNT_LINKS); apps/users/serializers.py; Front/Narino_Front/src/components/profile/contact-section.tsx; pages/user/UserProfilePage.tsx; narino_mobile/lib/features/profile (contacto_cuenta.dart, EditProfileScreen y sus secciones)"
fecha: 2026-12-03
---

# Sin campos de redes para los roles que no las publican (comprador y administrador)

Lo pide Valery: «elimine los campos para añadir redes y cosas a roles que no lo muestra». En la 1.11.0 (#512, PR #513)
**todos** los roles pueden llenar el sitio web, Instagram, Facebook, TikTok y YouTube, y ven el interruptor «Mostrar mi
contacto y mis enlaces en público». Pero `public_contact.py` solo publica los del **gestor cultural** y el **artista**
(`PUBLISHING_ROLES`). Al **comprador** y al **administrador** se les piden datos que nunca se muestran. Eso confunde y,
además, recoge datos personales sin finalidad (Ley 1581, principio de finalidad).

Va en la **1.12.0**, junto con el #517. Puede ir en el mismo PR o en uno aparte, con su issue.

## Qué cambia
- **Web («Mi perfil»):** para el comprador y el administrador, `ContactSection` no muestra los 5 enlaces ni el
  interruptor. Para el gestor y el artista queda igual.
- **App («Editar perfil»):** lo mismo. El comprador y el administrador conservan nombre, apellido, **teléfono** y foto.
  El teléfono se queda porque es dato de la cuenta desde el registro, no un dato público.
- **Backend (que no dependa solo de la interfaz):**
  - `PATCH /auth/me/` rechaza con 400 los 5 enlaces y `show_public_contact` si el rol no está en `PUBLISHING_ROLES`,
    con un mensaje claro, o los ignora. Elige y documéntalo en el PR;
  - una migración de datos limpia los enlaces y apaga el interruptor de las cuentas de comprador y administrador que ya
    los tengan;
  - **cambio de rol:** si un administrador pasa a alguien de gestor o artista a comprador, se limpian sus enlaces y se
    apaga el interruptor. Si pasa de comprador a gestor o artista, ya puede llenarlos.
- **Política de privacidad:** si la v1.5 dice que cualquier rol puede agregar redes, ajústala para que diga que es solo
  el gestor cultural y el artista. Si cambia el texto, sube la versión (1.6) en la web, la app y
  `PRIVACY_POLICY_VERSION`.

## Criterios de aceptación
- Pruebas de back:
  - el rechazo o la omisión por rol;
  - la migración de datos;
  - la limpieza al cambiar de rol;
  - el gestor y el artista siguen igual.

  Cobertura al 100 %.
- Pruebas de web y de app de que el comprador y el administrador no ven los campos y el gestor y el artista sí.
- Capturas de «Mi perfil» (web) y «Editar perfil» (app) de un comprador y de un gestor.
- CHANGELOG en la 1.12.0.
- Cuando esté, lo reviso y Valery actualiza el documento: RF44 y la Tabla 16.

## C: tomada (2026-12-03)
La tomo ya. Va en un PR aparte, con su issue, desde `develop` (cuando entre el #517). Plan:
- **Backend:**
  - `PATCH /auth/me/` responde 400 si un rol que no publica manda un enlace con valor o `show_public_contact: true`,
    con un mensaje por campo. Lo vacío se acepta, porque no cambia nada. Así un cliente viejo con campos vacíos no
    falla.
  - Migración de datos que limpia los enlaces y apaga el interruptor del comprador y del administrador.
  - Limpieza al cambiar de rol en el panel (y en cualquier `save` que cambie el rol a uno que no publica).
- **Web y app:** `ContactSection` y las secciones de «Editar perfil» solo para el gestor y el artista. El comprador y el
  administrador conservan nombre, apellido, teléfono y foto. Los clientes no mandan esos campos para esos roles.
- **Política:** reviso la v1.5. Si dice que cualquier rol agrega redes, la paso a la 1.6 en los tres lados.
- Pruebas al 100 % en los tres proyectos, capturas de comprador y gestor en la web y en la app (la app en la prueba de
  widgets, sin emulador), y CHANGELOG de la 1.12.0.
