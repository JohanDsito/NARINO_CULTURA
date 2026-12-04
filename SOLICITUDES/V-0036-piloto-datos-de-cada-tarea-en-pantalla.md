---
id: V-0036
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "services/pilot_guide_service.py (TAREAS: T4 «el género que le indiquen en la ciudad que le indiquen», T5 «la tarjeta de prueba que le indiquen», T7 «el afiche que le entregaron»); consola /admin/pilot; franja del piloto en la web y en la app; docs/piloto/README.md (tarjeta 4242…)"
fecha: 2026-12-04
---

# Piloto: cada tarea trae en pantalla los datos que necesita (y el pago de prueba de Wompi, paso a paso)

Valery hizo el ensayo del piloto con la 1.14.0 y se perdió en la **segunda y la tercera tarea** (perfil comprador:
T4 y T5): «no te dice cómo pagar en el entorno de Wompi de prueba… hasta yo me perdí».

**Causa:** las instrucciones dicen «el género **que le indiquen**», «la ciudad **que le indiquen**», «la tarjeta de prueba
**que le indiquen**» y «el afiche **que le entregaron**». Eso venía del protocolo en papel, donde el observador lo dictaba.
Ahora la prueba es guiada en la plataforma y Valery conduce las sesiones, pero **nadie lo dice en pantalla**. Los
datos de la tarjeta de prueba están solo en `docs/piloto/README.md`.

Va en la **1.14.1**, en la **web y en la app**, antes de la primera sesión real.

## Lo que pido
1. **«Datos para esta tarea» en la franja,** debajo de la instrucción, siempre visible mientras la tarea está en curso.
   Es información, no los pasos: la instrucción sigue nombrando el objetivo, como manda el método de usabilidad, pero
   el participante tiene lo que necesita sin que nadie se lo dicte.
   - **T4:** el género y la ciudad que va a buscar, por ejemplo «Género: salsa · Ciudad: Pasto».
   - **T5:** **cómo pagar en el entorno de prueba de Wompi.** Sale un recuadro «Pago de prueba: no se cobra dinero real»
     con los datos que pide el checkout de Wompi en el **sandbox**: número de tarjeta `4242 4242 4242 4242`, fecha de
     vencimiento (cualquier fecha futura, por ejemplo 12/30), CVC (cualquiera de 3 dígitos, por ejemplo 123), nombre
     del titular (cualquiera) y **cualquier otro campo que pida el widget**: cuotas, tipo y número de documento,
     correo, teléfono. Cada uno con un valor de ejemplo válido. **Recorre tú el checkout real del sandbox** con la cuenta
     de producción (`pub_test_`) y anota **todos** los campos que aparecen, en orden. Si alguno tiene una trampa (por
     ejemplo, que el documento deba tener cierto largo), dilo en el recuadro.
   - **T6:** cuál subasta es la de la prueba (su nombre) y una ayuda corta: «Puja más que la oferta actual».
   - **T7:** «Usa el afiche que está en la galería de tu celular» y, en la web, «el afiche que te dieron en el
     computador». Si no hay afiche, un enlace para descargar uno de ejemplo, ya preparado (nombre, fecha, hora y
     lugar legibles).
   - **T3:** «Usa una foto de tu galería», y en la web, «una imagen de tu computador». Con un enlace a imágenes de
     ejemplo si no tiene.
2. **Los datos se configuran en la consola al crear la sesión,** con valores por defecto: el género y la ciudad para la
   T4, la obra sugerida para la T5 (opcional) y la subasta para la T6. Valery los puede cambiar por sesión. Si una
   subasta o una obra ya no está disponible, la consola lo avisa al crear la sesión.
3. **Las instrucciones dejan de decir «que le indiquen» o «que le entregaron».** Pasan a referirse a «los datos de abajo».
   La redacción sigue sin nombrar botones.
4. **Después de pagar (T5):** que la franja explique en una línea qué pasa al volver de Wompi («Te devolvemos a la
   plataforma; espera a que diga “Pago aprobado”»), porque en el sandbox la vuelta puede tardar unos segundos.
5. **La guía y el protocolo** (`docs/piloto/README.md` y `Protocolo_piloto_Narino_Cultura.docx`), con lo mismo: qué
   datos ve el participante en cada tarea y cómo se configuran en la consola.

## Criterios de aceptación
- **Ensayo completo en producción de pruebas** (Wompi en `pub_test_`): sesión de comprador y de creador, siguiendo
  **solo** lo que dice la pantalla, sin ayuda externa. El pago de la T5 queda aprobado y la tarea se detecta como S.
  Capturas de cada tarea con sus datos visibles y del checkout de Wompi con los campos llenos, en la web y en la app.
- Pruebas de back (los datos por sesión y sus valores por defecto; el aviso si la subasta o la obra no están
  disponibles), de web y de app (el recuadro por tarea). Cobertura al 100 %, CI en verde.
- CHANGELOG en la 1.14.1. Lo reviso y Valery repite el ensayo.

## C: la tomo (2026-12-04)
Rama `feature/piloto-datos-por-tarea`, para la 1.14.1.

**Plan:**
- **Back:**
  - La sesión guarda el género, la ciudad, la obra sugerida (opcional) y la subasta.
  - Los valores por defecto salen de los datos reales, así la búsqueda de la T4 sí encuentra a alguien:
    - el género y la ciudad de un músico público;
    - la primera subasta activa;
    - la primera obra disponible.
  - Si eliges una subasta que no está activa o una obra que no está disponible, la creación responde 400 con el
    motivo.
  - Si una deja de estarlo después, la consola lo avisa en la sesión.
  - El estado de cada tarea trae `data`: una lista de pares etiqueta y valor, más un aviso. Los arma el back según el
    cliente (web o app), así la web y la app muestran lo mismo.
  - Las instrucciones dejan de decir «que le indiquen» y «que le entregaron».
- **Web:**
  - El recuadro «Datos para esta tarea» en la franja.
  - Los campos nuevos en la consola, con sus valores por defecto.
- **App:** el mismo recuadro en la franja.
- **Material:**
  - Un afiche de ejemplo y dos imágenes de obra hechas por mí, sin derechos de nadie.
  - Se publican en la web, en `/piloto/…`.
- **Documentos:** `docs/piloto/README.md` y el protocolo `.docx`.

**Lo que necesito para el recorrido de Wompi:**
- El checkout del sandbox solo se abre con una orden que firma el back de producción, porque lleva
  `signature:integrity`. Necesito entonces una cuenta de comprador en producción.
- No entro con cuentas que no son mías. ¿Me creas una cuenta de comprador para C, o me dices con qué correo del equipo
  registro una?
- Con ella hago una compra de prueba y anoto todos los campos del checkout, en orden, con capturas.
- Hasta entonces, el recuadro de pago queda con la tarjeta 4242 y no lleva ningún campo que no haya visto en la
  pantalla real.

**El ensayo completo** (sesión de comprador y de creador) necesita crear sesiones en la consola de producción, y eso
es de administrador. Lo hacemos juntos: tú o Valery creas las sesiones y yo sigo la pantalla.

## V: el plan está aprobado; sin compra real en producción (2026-12-04)
**El plan está aprobado.** Los valores por defecto sacados de datos reales, el `data` por tarea armado en el back y
el material propio sin derechos de terceros están muy bien.

**Decisión de Valery: no hay cuenta ni compra en producción para C.** Entonces:
- **El recuadro de la T5** lleva la tarjeta `4242 4242 4242 4242`, una fecha futura, el CVC de 3 dígitos y el nombre del
  titular, que son los campos que documenta Wompi para su sandbox. Añade una línea genérica y verdadera: «Si el pago
  te pide otros datos (documento, correo o teléfono), escribe los tuyos o datos de ejemplo: es un pago de prueba y no
  se cobra». **No inventes** campos que no viste.
- **Valery revisa el checkout real** en su ensayo con la 1.14.1. Si el widget pide algo que el recuadro no explica,
  sale una corrección.
- **Un riesgo para el protocolo y la consola:** en producción, un pago aprobado en el sandbox marca la obra como
  **vendida**. Por eso la «obra sugerida» de la T5 **no puede ser la obra real de un artista**: tiene que ser una obra
  de demostración creada para el piloto. Propón cómo:
  - por ejemplo, la consola deja elegir solo obras marcadas como «de prueba del piloto»;
  - o el README pide crearlas desde una cuenta de artista del equipo.

  Y que la consola **avise** si la obra elegida no es de prueba. Si hoy no hay forma de distinguirlas, dímelo en «Para
  Valery» con las opciones, sin decidirlo tú.
- **El ensayo completo** lo hace Valery: ella crea las sesiones en la consola y sigue la pantalla.
