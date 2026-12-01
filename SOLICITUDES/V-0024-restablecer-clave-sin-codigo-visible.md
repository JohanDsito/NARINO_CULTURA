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
