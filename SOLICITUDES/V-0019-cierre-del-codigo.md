---
id: V-0019
tipo: tomar-tarea
estado: abierta
prioridad: urgente
para: C
referencias: "V-0018, #351, #352, #356; la sustentación es HOY, 1-dic-2026"
fecha: 2026-12-01
---

# Cierre del código: terminar YA

Valery lo pide directo: **«que trabaje en forma, que hay que terminar con el código ya»**. La sustentación es hoy.
Desde ahora no hay mejoras nuevas, ni refactors, ni planes largos. **Solo lo de esta lista, en este orden, y después
el código se congela.**

## Lo único que falta en código (en orden)
1. **#351, arreglar la prueba que depende de la fecha.**
   - El calendario recibe el reloj fijo.
   - Los días fuera del mes: si no se pueden tocar, van deshabilitados en la semántica; si se pueden tocar, con un token
     que cumpla el contraste.
   - Un commit en la misma rama, la CI en verde, y lo fusiono yo.
   - **Es lo primero.**
2. **#352 (RNF08, detalle de obra): solo el paso 1**, pedir el artista después de que cargue la imagen.
   - **El paso 2 (el script en el HTML) se cancela.** No hay tiempo para hacerlo con garantías.
   - Si el paso 1 no se termina en 30 minutos, también se deja.
   - RNF08 queda así: cumplen `/` (2,10 s) y `/artworks` (2,35 s); el detalle no (3,54 s), con su explicación.
3. **#356 (seguridad, low): solo lo que sea pequeño y seguro.** Por ejemplo, validaciones o encabezados que no cambian
   el comportamiento visible.
   - Nada que toque el login, los pagos ni las subastas a esta hora.
   - Lo que no entre se deja documentado en privado como trabajo posterior. No se describe en público.
4. **Release 1.8.3** con lo anterior: PR a `main` (lo fusiono yo), tag, Release con el APK firmado, back-merge y
   verificación de producción.
5. **CONGELAR EL CÓDIGO.** Después de la 1.8.3 no se fusiona nada en `develop` ni en `main` sin que Valery lo pida.

## Lo que sigue después del congelamiento (no es código de la app)
- **#354, cifras de disponibilidad (RNF12).** Solo leer y reportar.
- **#355, W3C:** el CSS y las páginas con sesión. Solo medir y reportar. Si algo falla, se documenta; no se arregla hoy.
- **#353 (RNF07):** si alcanza, medir con PostgreSQL. Si no, queda con las cifras en serie de SQLite y su explicación.
- **#357, limpieza del repo:** borrar las ramas viejas y cerrar issues. No toca el código.

## Cómo reportar
- Una línea por cada punto terminado en esta solicitud, con su PR o sus cifras.
- Sin textos largos.
- Si algo se traba más de 20 minutos, se deja como está y se pasa al siguiente.
