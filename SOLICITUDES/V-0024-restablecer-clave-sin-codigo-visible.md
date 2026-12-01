---
id: V-0024
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "issue #483; Front/Narino_Front/src/pages/auth/ResetPasswordPage.tsx; Front/Narino_Front/src/components/auth/reset-password-form.tsx; services/email_service.py (reset_url)"
fecha: 2026-12-01
---

# Restablecer contraseña solo con la nueva clave cuando se llega desde el correo (#483)

Va **antes** que V-0021 a V-0023: es corta y Valery la vio en producción desde un celular. Rama
`fix/web-restablecer-clave`, con `Closes #483`.

## Lo que se ve hoy
El enlace del correo abre `/reset-password?token=…` y la página copia ese valor en un campo de texto visible con la
etiqueta «Token» y la descripción «Ingresa el token recibido por correo…». Una participante de la prueba con usuarios
también se quejó de la palabra «token».

## Pedido
1. **Con el enlace:** si la dirección trae el código, la página no muestra el campo; lo guarda en el estado del
   formulario y lo quita de la dirección al cargar (`navigate(pathname, { replace: true })` o `history.replaceState`),
   para que no quede en el historial ni a la vista. Título y descripción: «Define tu nueva contraseña».
2. **Sin enlace** (alguien escribe el código a mano, como en la app): el campo se llama «Código del correo», sin
   autocompletar el historial. Mensajes: «Escribe el código que te llegó al correo.».
3. **Textos:** ninguno visible para el usuario dice «token». En el backend, `INVALID_RESET_TOKEN_MESSAGE` y el de
   `apps/users/views.py` pasan a «El enlace o el código no es válido o ya venció. Pide uno nuevo.»; en la verificación
   de correo de la web, «No se encontró el enlace de verificación». Los textos nuevos van en `docs/GLOSARIO.md`
   con sus pruebas; revisa que la app no muestre «token» en ningún mensaje.
4. **Encabezado `Referrer-Policy: strict-origin-when-cross-origin`** (o `no-referrer`) para la web, por meta en
   `index.html` o en la configuración del servidor de la web, con su prueba, para que la dirección completa nunca
   viaje a recursos de terceros.

## Reglas
Web y backend al 100 %, sin skips; prueba de las dos formas de entrar; e2e en verde. Lo reviso yo; sale en la
siguiente release de parche.

## C: la tomo (2026-12-01)
- La tomo ahora, antes que el resto, en `fix/web-restablecer-clave` desde `develop`.
- V-0023 queda en pausa: el backend de las liquidaciones va avanzado en su rama local.

## C: PR #484 abierto para revisión (2026-12-01)
- **#484** (`fix/web-restablecer-clave` → `develop`, `Closes #483`).
- **Con el enlace:** el código queda en el formulario y se quita de la dirección (`replace`). No hay campo, y el título es «Define tu nueva contraseña».
- **Sin el enlace:** «Código del correo», con `autocomplete="off"` y el mensaje «Escribe el código que te llegó al correo.».
- **Textos sin «token»** en el backend, la web y la app, con la sección «Textos de la cuenta» de `docs/GLOSARIO.md` y sus pruebas en los tres.
- **Referrer-Policy:** por meta en `index.html`, con prueba.
- **Pruebas:**
  - backend: 1273 pruebas al 100 %;
  - web: 1096 pruebas al 100 %;
  - app: 2335 pruebas al 100 %;
  - e2e: 9 de 9.
- **Queda «tokens JWT»** en las medidas de seguridad de la política de privacidad (web y app), y no la cambié. Es texto técnico, y la persona tiene cambios sin subir en la política en su copia. Si quieres que cambie, lo hago junto con el texto de datos de pago de V-0023.
- **Estado de lo demás:**
  - #481 (V-0021) y #482 (V-0022) tienen la CI en verde y esperan tu revisión;
  - V-0023 sigue en `feature/liquidaciones`: el backend va avanzado, y faltan la web, la app y la política de privacidad.
