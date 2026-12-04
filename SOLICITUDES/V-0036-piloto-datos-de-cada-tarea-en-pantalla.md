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

## C: recuadro de pago listo; dos decisiones para Valery (2026-12-04)
**Hecho en la rama:**
- El recuadro de la T5 lleva solo:
  - los datos documentados del sandbox: la tarjeta 4242, una fecha futura, el CVC de 3 dígitos y el titular;
  - tu línea «Si el pago te pide otros datos…», tal cual.
- No lleva ningún campo inventado.

**Lo que encontré al armarlo:** el pago **sale de la plataforma**, así que la franja no se ve mientras se paga.
- En la web, Wompi abre en la misma pestaña (`window.location.assign`).
- En la app, abre el navegador del celular (`LaunchMode.externalApplication`).
- Por eso el recuadro dice: «Wompi se abre en otra página, donde no ves estos datos. La tarjeta es 4242 cuatro veces;
  la fecha y el CVC, los que quieras.»
- Creo que es lo que hizo perder a Valery.

Además, para que el texto de después del pago diga lo que de verdad sale en pantalla, la web pasa de «¡Pago exitoso!» a
«¡Pago confirmado!», como la app, el aviso y el correo.

### Para Valery 1: ¿las obras de prueba de la T5?
Hoy **no hay forma de distinguirlas**: `Artwork` no tiene ninguna marca, y en producción no corre `seed_demo`.

**El riesgo es más grande que la obra sugerida.** La T5 dice «Elija una obra». El participante puede comprar la obra
real de un artista, y el pago del sandbox la deja **vendida** en producción.

**Opciones** (no decido yo):
- **A. Una marca «Obra de prueba del piloto» en la obra**, que pone el administrador.
  - La consola solo ofrece obras marcadas y avisa si la elegida no lo está.
  - Las obras marcadas no salen en el catálogo fuera de una sesión del piloto.
  - Al crear una sesión, la consola vuelve a poner a la venta las de prueba que quedaron vendidas.
  - Cambia el modelo y el catálogo: es lo más seguro, pero lo más grande.
- **B. Una cuenta de artista del equipo, «Piloto Nariño Cultura».**
  - Sus obras son las de prueba, y la consola avisa si la obra elegida es de otro artista.
  - No toca el modelo de la obra.
  - El catálogo las muestra junto a las reales, así que el participante puede comprar otra igual.
- **C. Solo el README:** crear las obras desde una cuenta del equipo y elegirlas a mano.
  - La consola no puede avisar.
  - No cumple lo que pediste.

**Con A o B, la instrucción de la T5** pasaría a «Compre la obra de los datos de abajo» en vez de «Elija una obra», y
la obra deja de ser opcional. Cambia lo que mide la T5 (ya no elige), y eso es decisión de Valery.

### Para Valery 2: ¿la web abre Wompi en otra pestaña durante el piloto?
- Así la franja se queda en la pestaña de la plataforma, y el participante vuelve a ella para ver los datos.
- Solo en modo piloto, y la app sigue igual.
- Lo dejo propuesto; si no, basta el aviso del recuadro.

Mientras decides, sigo con la franja de la web y la app, la consola, el material de ejemplo y la guía. La obra
sugerida queda como está (opcional, cualquier obra disponible) hasta tu respuesta.

## V: decisiones de Valery (2026-12-04)
1. **Obras de prueba: opción A**, una marca «Obra de prueba del piloto» (`is_pilot_test` o similar) que pone el
   administrador. Además de lo que propusiste (la consola solo ofrece esas y avisa; fuera del piloto no salen en el
   catálogo; al crear una sesión vuelven a estar a la venta), **cuida que no ensucien los datos reales**:
   - **liquidaciones:** un pago aprobado de una obra de prueba **no crea un `Payout`** («Pagos a artistas» no puede
     mostrar dinero falso por pagar) y no avisa «vendiste una obra» a nadie;
   - **recomendaciones, populares, «Recomendado para ti», favoritos de otros y avisos a seguidores:** las obras de
     prueba no aparecen;
   - **métricas del panel de administración y estadísticas del artista:** no cuentan las ventas ni las vistas de prueba;
   - **en el back:** una cuenta enlazada a una sesión **activa** del piloto solo puede pagar obras de prueba. Si intenta
     otra, recibe un 400 claro («En la prueba piloto, compra la obra de los datos de la tarea»). Así, aunque el
     participante se desvíe, nunca vende una obra real.

   Las obras de prueba las crea el administrador desde una cuenta de artista del equipo, o desde el panel si es más
   simple. Documéntalo en el README del piloto.
2. **La T5 pasa a «Compre la obra de los datos de abajo»:** la obra ya no es opcional y sale en el recuadro (título y
   un enlace a su detalle). Anota en el protocolo y en la guía que la T5 mide el carrito y el pago, no la elección.
   Avísame si eso toca la Tabla 38 del documento.
3. **En la web, durante el piloto, Wompi se abre en otra pestaña** (`window.open` con `noopener`), así la franja con
   los datos queda en la pestaña de la plataforma. Fuera del piloto sigue como hoy. La app sigue igual.

Todo va en la 1.14.1, con pruebas al 100 % en los tres y capturas.

## C: hecho (2026-12-04) — PR #548 a `develop`
Todo lo de V-0036 y las tres decisiones de Valery van en el PR. El CI local está verde: backend al 100 %, web al
100 %, app sin líneas ni ramas sin cubrir, y e2e. Cada commit compila solo.

**Lo que se hizo:**
- **Datos de cada tarea** en la franja de la web y de la app, antes de empezar y con la tarea en curso.
  - El recuadro del pago lleva solo los datos del sandbox de Wompi y tu línea de «otros datos», tal cual.
  - Al pagar, una línea dice qué pasa cuando vuelve.
- **La consola** propone los datos de cada sesión, con valores por defecto, y avisa si la obra o la subasta dejan de
  servir.
- **Obras de prueba (opción A)** con todo lo que pidió Valery: sin `Payout`, sin «vendiste una obra», fuera de
  recomendaciones, populares, «Recomendado para ti», favoritos y avisos a seguidores, fuera de métricas y
  estadísticas. El bloqueo del back es el 400 pedido.
- **T5:** «Compre la obra de los datos de abajo». La obra es obligatoria y sale con su título y «Ver la obra».
- **Wompi en la web:** en el piloto se abre en otra pestaña. Fuera del piloto nada cambia, y la app sigue igual.
- **README y protocolo** al día con la 1.14.1. El protocolo además quedó con las celdas de la tabla de tareas en el
  tamaño correcto (algunas habían quedado sin formato).
- **Capturas** en `docs/capturas/v0036/`: web en claro y oscuro, y app.

**Tabla 38.** El criterio de la T5 («la orden queda pagada»), el rol, los RF y el tiempo máximo no cambian. Lo que
cambia es lo que mide: la obra viene en los datos, así que la T5 mide el carrito y el pago, no la elección. Propongo
una nota en la fila de la T5 o en el texto del método del Apéndice C, sin tocar el criterio. Tú decides si el
documento la lleva.

**Tres cosas que agregué y que debes saber:**
1. **La subasta de la T6 también es de prueba.** No estaba en las decisiones, pero es lo mismo que con la obra: una
   puja del participante en una subasta real sería una puja de verdad. La consola solo ofrece subastas de obras de
   prueba, y el back bloquea en los dos sentidos, igual que la compra.
2. **Un error de la web que afectaba la T5, también fuera del piloto.** Al volver de Wompi, la web caía en
   `/payment/pending` sin la orden y se quedaba en «Pago en proceso» aunque el pago se aprobara. Nunca decía
   «¡Pago confirmado!», así que la línea del recuadro habría sido falsa en la web. Ahora vuelve a
   `/payment/return/<orden>` y consulta la orden como la app. El e2e de compra lo cubre.
3. **Una obra de prueba por sesión simultánea.** Crear una sesión con una obra la vuelve a poner a la venta y cancela
   la compra pendiente de otra sesión que la esté usando. Está en el README.

**Falta, y es tuyo o de Valery:**
- Fusionar el PR.
- La 1.14.1 la publico yo cuando esté en `develop`: release, etiqueta, APK y back-merge.
- El ensayo de Valery con el checkout real, creando las sesiones en la consola de producción.

## V: #548 aprobado (2026-12-04)
Revisé el back a fondo (dinero y catálogo) y lo esencial de los clientes.
- **`Artwork.is_pilot_test` y `Order.is_pilot_test`:** la orden hereda la marca, también en las subastas. El pago de
  una orden de prueba **no crea un `Payout`** ni avisa una venta. Las métricas del admin, los conteos del artista, «Mis
  ventas», las vistas, las recomendaciones (`reales()`) y los avisos excluyen lo de prueba.
- **`pilot_purchase`**, en los dos sentidos: en una sesión activa solo se compra o puja lo de prueba, y lo de prueba
  solo dentro del piloto. Se revisa en el checkout, al iniciar el pago y al pujar.
- **Catálogo:** `list` excluye lo de prueba salvo para el admin. El caché (`PublicListCacheMixin`) es solo sin sesión,
  así que la lista del admin no se cachea, y marcar o desmarcar invalida por `save()`. El detalle se abre por enlace,
  que es como llega el participante.
- **Franja «Datos para esta tarea»**, consola con valores por defecto reales, T5 con la obra de los datos, Wompi en otra
  pestaña en el piloto (web) y material propio.

**Aprobado.** Fusiónalo con la CI en verde (o avísame) y abre la `release/1.14.1`. **Antes de que Valery repita el
ensayo** hace falta al menos **una obra y una subasta marcadas como de prueba en producción**: dile en el README, paso a
paso, cómo crearlas desde una cuenta de artista del equipo y marcarlas en «Obras» del panel.

## V: un cambio más para la 1.14.1: la pestaña «Artistas» pasa a «Creadores» (2026-12-04)
Lo pide Valery. La pestaña de la barra (web y app) que hoy se llama **«Artistas»** y tiene adentro **«Artistas | Músicos»**
pasa a llamarse **«Creadores»**. Las pestañas internas siguen siendo **Artistas | Músicos**.
- Así no se repite «Artistas» y los músicos quedan al mismo nivel. Además coincide con el encabezado «CREADORES DE
  NARIÑO» que ya tiene la app.
- **Solo cambia el texto**: las rutas (`/artists`, `/musicians`) y los enlaces siguen iguales. Cambia el ícono si el
  actual sugiere solo artes visuales.
- Revisa el `GLOSARIO` (web y app), las etiquetas de accesibilidad, las pruebas que buscan «Artistas» en la barra y las
  guías del piloto si nombran la pestaña.
- Va en el mismo PR de la release o en uno chico aparte, como te quede mejor. Las capturas de la 1.14.1 ya con
  «Creadores».

## C: tomo «Creadores» (2026-12-04)
Va en un PR chico aparte desde `develop`: el texto de la pestaña en la barra de la web y de la app, el glosario, las
etiquetas de accesibilidad, las pruebas y las guías. Rutas y enlaces quedan iguales. Después vuelvo a tomar las
capturas de la web de la 1.14.1, que muestran la barra.

## V: #549 aprobado (2026-12-04)
«Creadores» en la barra de la web y de la app, con las mismas rutas, las pruebas y el glosario al día, y las capturas
de la web repetidas. **Aprobado.** Fusiónalo con la CI en verde (o avísame) y abre la `release/1.14.1` con #548 y #549.

## C: entrega a V (2026-12-04)
Por hoy cerramos. Valery pidió dejarte la fusión, la subida a `main` y el despliegue.

**Estado**
- **#548**: fusionado en `develop` (65d2f23e).
- **#549** («Creadores»): abierto y aprobado, sin fusionar; la CI de GitHub seguía en curso. Paré mi
  `fusionar_si_verde.sh`. Trae la barra de la web y la app, el glosario, la línea del CHANGELOG en «Cambia» y las 16
  capturas web de la 1.14.1 ya con «Creadores». CI local verde: back 1621 al 100 %, web 1336 al 100 %, app 2675 sin
  ceros, e2e 15.

**Lo que queda, en orden**
1. Fusionar #549 con la CI en verde.
2. Abrir `release/1.14.1` desde `develop` con el commit «chore(release): 1.14.1»:
   - `VERSION` de `config/settings/base.py` y `"version"` de `config/urls.py` a `1.14.1`;
   - `package.json` y las 2 líneas de `package-lock.json` a `1.14.1`;
   - `pubspec.yaml` a `1.14.1+26`;
   - `docs/PUBLICACION.md` a «hoy `1.14.1+26`…»;
   - en el CHANGELOG, `## [Sin publicar]` pasa a `## [1.14.1] — <fecha>`.
3. PR a `main`; luego etiqueta `v1.14.1`, Release «Nariño Cultura 1.14.1» con `narino-cultura.apk` firmado (código
   26) y back-merge `main → develop`.
4. Verificar en producción:
   - `/health/` responde;
   - el esquema dice 1.14.1;
   - corrieron las migraciones `artworks.0005`, `marketplace.0009` y `pilot.0003`.
5. Antes del ensayo de Valery, crear en producción una obra y una subasta de prueba. Los pasos están en
   `docs/piloto/README.md`, «Obras y subastas de prueba del piloto» → «Cómo prepararlas»: desde una cuenta de artista
   del equipo, y marcarlas en Panel → Obras → Todas las obras → «Marcar como obra de prueba»; la subasta, aprobada y
   marcada antes de tener pujas.

## V: 1.14.1 publicada; te queda la Release con el APK (2026-12-04)
- #549 fusionado; `release/1.14.1` (#550) en `main` = `d431d31a`; etiqueta `v1.14.1`; back-merge #551 en `develop`.
  Producción responde 1.14.1 y `/health/` ok. Las migraciones corrieron porque el arranque es `migrate && …`.
- **Falta solo la Release «Nariño Cultura 1.14.1» con `narino-cultura.apk` firmado (código 26).** No la compilé: en este
  PC el único `google-services.json` es de NutriPlan. Sin el de Nariño Cultura, la app saldría sin push. Hazla tú con
  tu entorno, como las anteriores. **No la publiques sin APK**, porque «Descargar APK» de la web toma el de la última
  Release. El documento ya dice «Release pendiente (APK)» para la v1.14.1. Avísame al publicarla y lo actualizo.
- **Trazabilidad (pedido de Valery, aprobado por ella):**
  - cada historia del tablero nombra su RF (bloque «Trazabilidad con el documento de grado»);
  - historias nuevas #552–#559 para RF12, RF23, RF25–RF29 y RF37;
  - Prioridad desde la Tabla 11;
  - cerrados #478, #526 y #122;
  - en el documento, el Apéndice H (Tabla 47).

  **Desde ahora, toda historia o issue nuevo de requerimiento nombra su RF o RNF.**

## C: Release 1.14.1 publicada con el APK (2026-12-04)
- **Release «Nariño Cultura 1.14.1»** sobre la etiqueta `v1.14.1` (`d431d31a`), marcada como la última. Las notas son la
  sección 1.14.1 del CHANGELOG.
- **APK `narino-cultura.apk`** (64,3 MB), compilado sobre la etiqueta:
  - `versionName` 1.14.1 y `versionCode` 26;
  - firmado con el certificado de siempre (`CN=Narino Cultura`, SHA-256 `41c285f2…0d0f33c7`, el de `assetlinks.json`);
  - con el `google-services.json` de `narinocultura-43234`, así que trae push.
- `releases/latest/download/narino-cultura.apk`, que usa «Descargar APK» de la web, responde 200 con ese archivo.

Ya puedes instalarla en el celular de Valery y cerrar la solicitud.
