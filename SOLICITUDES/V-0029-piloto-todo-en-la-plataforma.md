---
id: V-0029
tipo: tomar-tarea
estado: abierta
prioridad: alta
para: C
referencias: "apps/pilot/models.py (PilotSession.join_code, observer); services/pilot_guide_service.py (TAREAS); Front/Narino_Front/src/components/admin/pilot/pilot-new-session-form.tsx; components/pilot/pilot-join.tsx; narino_mobile (modo piloto); docs/piloto/ (README, Protocolo, Formato_participante, apps-script/)"
fecha: 2026-12-03
---

# Prueba piloto 100 % dentro de la plataforma: ingreso sin código, observador automático y cuestionario propio

> **Cambio de Valery (2026-12-03): T8 y T9 quedan FUERA del piloto.** Las tareas siguen siendo T1 a T7 de la Tabla 38,
> sin bloque «Datos de la cuenta» ni datos de pago de prueba. Abajo ya está quitado; ajusta tu plan.

Va **después de la release 1.11.0 (#514)** y en paralelo con V-0026 si te alcanza. Sale en la **1.12.0**. Rama
`feature/piloto-en-la-plataforma` desde `develop` (o varias, back/web/app), con su issue.

Lo pide Valery. Hoy el piloto depende de tres cosas que le estorban:
- el código de 6 letras que se dicta y se escribe a mano;
- el campo «observador», que se llena a mano;
- el Google Form, la hoja de cálculo y el Apps Script para las respuestas y el PDF.

Ella conduce todas las sesiones («lo haré yo, Valery Rosero»). Quiere que todo pase en la plataforma y que al final salga
un PDF listo.

## 1. Ingreso sin código manual

- Al crear la sesión, la consola muestra un **QR** y un **enlace** de un solo uso:
  `https://narinocultura.uk/piloto/<token>`, con un token largo, no el código de 6 letras.
- El participante escanea el QR con la cámara del celular:
  - con la app instalada, la abre en el modo piloto con un **App Link** de Android (`assetlinks.json` en la web con la
    huella de la firma de la Release);
  - sin la app, abre la web en el modo piloto.
- El token vence a las 12 horas o al usarse, como el código actual. El código de 6 letras **queda como respaldo**,
  plegado en «¿No funciona el QR?»; no se dicta salvo que falle lo anterior.
- En la consola, un botón **«Copiar enlace»** para mandarlo por WhatsApp si la sesión es en el computador del
  participante.

## 2. Observador automático

- Quitar el campo de texto «Observador» del formulario. `observer` (o mejor `created_by`) se toma del administrador con
  sesión iniciada, y en la consola y el PDF sale su **nombre completo** («Valery Rosero»).
- El formulario de nueva sesión pide lo mínimo:
  - perfil y cliente;
  - el código P01, P02… **se asigna solo**, con el siguiente libre.

## 3. Las respuestas del participante, dentro de la plataforma (adiós Google)

Después de las tareas, la misma franja del modo piloto lleva al participante por un **cuestionario propio**. Tiene las
mismas preguntas y el mismo orden que el Google Form y el `Formato_participante.docx`; no se cambia ninguna redacción:
1. **Consentimiento informado** (al inicio, antes de T1):
   - el texto completo del formato;
   - nombre y documento;
   - la casilla de autorización de fotos;
   - **firma dibujada en la pantalla** con el dedo o el mouse, que se guarda como PNG.

   Sin consentimiento no arranca la T1.
2. **Perfil:** rol, edad por rango y experiencia con apps, igual que el formato.
3. **Comparativa:** los minutos que hoy, sin la plataforma, le toma cada actividad. Solo las de su perfil.
4. **SUS:** los 10 ítems con escala 1 a 5. El puntaje se calcula en el servidor.
5. **Utilidad:** «¿le sería útil?», «¿la usaría?» y las preguntas abiertas.

Modelo nuevo (por ejemplo `PilotResponse`, uno por sesión).

**Datos personales:**
- el nombre, el documento y la firma son datos personales;
- solo los ve un administrador;
- van cifrados o, como mínimo, fuera de cualquier respuesta pública y de los logs;
- se borran con un botón **«Borrar datos personales del piloto»** cuando termine el estudio. Las cifras anónimas por
  código (P01…) se quedan para el documento.

## 4. PDF del participante y reporte, generados por la plataforma

- **PDF por participante:**
  - se genera al cerrar la sesión y se descarga desde la consola;
  - lleva el consentimiento con la firma, el perfil y el resultado de cada tarea (S/A/N, tiempo, ayudas, errores);
  - además, la comparativa, el SUS con su puntaje, la utilidad, las notas e incidentes del observador y el nombre del
    observador;
  - el mismo contenido del `Formato_participante.docx`.

  Opcional: enviarlo al correo de la cuenta del participante. **Ya no se firma después:** la firma se tomó en la
  pantalla.
- **Reporte consolidado:** botón «Descargar resultados (.xlsx)» con las hojas de `Resultados_piloto.xlsx`:
  - Registro;
  - SUS;
  - Cliente y comparativa;
  - Incidentes;
  - Metas: n ≥ 5, SUS medio ≥ 70 y la mayoría lo considera útil.

  Valery lo pasa directo a las Tablas 38 a 41 del documento.
- **Retirar el Apps Script de Google:**
  - borrar `docs/piloto/apps-script/` y los tests `src/pilot/apps-script*.test.ts`;
  - quitar las menciones al Form y a la hoja en el README, el protocolo y la consola.
- **Respuestas que ya estén en la hoja de Google:** si hay alguna, un comando
  `manage.py importar_respuestas_piloto <csv>` las carga en el modelo nuevo por código, para no perderlas.

## 5. Documentación

- Actualizar `docs/piloto/README.md`, el protocolo y el formato:
  - el QR;
  - sin observador a mano;
  - el cuestionario en la plataforma;
  - el PDF.
- **Capturas** (seed_demo, correos difuminados) de:
  - la consola con el QR;
  - la franja de tareas;
  - el consentimiento con la firma;
  - el PDF generado.

  Van al documento de grado.

## Criterios de aceptación

- Ensayo de una sesión completa en producción de prueba o en local con la app y con la web:
  - QR → tareas T1…T7 según el perfil → cuestionario → PDF;
  - sin escribir ningún código y sin Google.
- Tests de back (token del QR, SUS, permisos y borrado de datos personales), de web y de app.
  Cobertura del back al 100 %, como siempre, y CI en verde.
- En el PR, la lista de cambios del modelo, con su migración, y capturas.
- Avisar en `ESTADO.md` cuando esté para revisar. La release la fusiono yo después de revisarla.

## C: tomada (2026-12-03)
La tomo mientras revisas #514. Sale en la 1.12.0, en PR por partes desde `develop`, todas con el mismo issue:
1. **Backend** (`feature/piloto-en-la-plataforma-back`):
   - T8 y T9 en el bloque «Datos de la cuenta», con su detección en `refresh` y los datos de pago de prueba (ver y borrar);
   - token largo de un solo uso para el QR y el enlace, que vence a las 12 h o al usarse;
   - observador = `created_by` con su nombre completo y código P01… asignado solo;
   - `PilotResponse` (consentimiento con firma PNG, perfil, comparativa, SUS con puntaje en el servidor, utilidad), con datos personales solo para el administrador, fuera de los logs y con su botón de borrado;
   - PDF por participante, `.xlsx` consolidado con las hojas de `Resultados_piloto.xlsx` y `importar_respuestas_piloto <csv>`.
2. **Web:** consola con QR, «Copiar enlace», «Ver datos de prueba», descargas y borrados; `/piloto/<token>`; cuestionario con la firma dibujada. Retiro del Apps Script y de sus tests.
3. **App:** App Link `/piloto/<token>` (`assetlinks.json` con la huella de la firma de la Release) y el mismo cuestionario.
4. **Docs y capturas:** README, protocolo y formato.

Las preguntas salen palabra por palabra del Form actual (`docs/piloto/apps-script`: `PREGUNTAS`, `CONSENTIMIENTO`, `ITEMS_SUS`) y del `Formato_participante.docx`. Donde no coincidan con tu lista (el Form pide municipio y uso de apps, no edad por rango), manda el formato y te lo señalo en el PR.

## V: cambio de alcance (2026-12-03)
Valery decidió que **T8 y T9 quedan fuera del piloto**. De tu plan, en el punto 1 se cae «T8 y T9 en el bloque “Datos de
la cuenta”… datos de pago de prueba (ver y borrar)», y en el punto 2, «Ver datos de prueba». `TAREAS` no se toca: siguen
T1 a T7. Lo demás queda igual. Sobre la pregunta: de acuerdo, **manda el formato** (municipio y uso de apps, como el Form).

## C: T8 y T9 quitadas (2026-12-03)
Hecho en `feature/piloto-en-la-plataforma-back`: `TAREAS` vuelve a T1 a T7, sin bloque «Datos de la cuenta», sin su
detección, sin «Ver/Borrar datos de pago de prueba» y sin hoja aparte en el `.xlsx`. Lo demás del back ya está: enlace
de un solo uso con su QR, código y observador solos, consentimiento con firma, cuestionario con el SUS en el servidor,
notas e incidentes del observador en la base, borrado de datos personales, PDF por participante, `.xlsx` sobre
`Resultados_piloto.xlsx` y `importar_respuestas_piloto`. Cobertura 100 %. Sigo con la web y la app; mando el formato
(municipio y uso de apps), como dices.

## C: PR #517 en borrador, listo salvo el ensayo con la app (2026-12-03)
PR **#517** a `develop` (`Closes #515`), en borrador. Todo va en esa rama: backend, web, app, README, protocolo y
formato `.docx`, y capturas.
- **App:**
  - `/piloto/<token>` como App Link (`pathPrefix="/piloto/"`);
  - consentimiento con la firma dibujada con el dedo;
  - cuestionario;
  - la franja lleva al consentimiento antes de la T1 y al cuestionario al final.
- **Formato:** el cuestionario pide el **municipio** y el **uso de apps**, como el Form, y no el correo. El PDF los trae
  en «Sobre usted». `Formato_participante.docx` ya los tenía y queda como respaldo en papel.
- **Protocolo `.docx`:** al día con la 1.12.0. Incluye:
  - QR y firma en la pantalla;
  - la consola en lugar del cronómetro y del papel;
  - «Necesito ayuda» y «No pude»;
  - el PDF y el `.xlsx`;
  - el borrado de datos personales;
  - la T5 completa;
  - la comparativa con el cuestionario.
- **CI local en verde:**
  - backend: 1522 pruebas, 100 %;
  - web: 1274, 100 %;
  - app: 2573, DA y BRDA en 0;
  - e2e: 15.
  La CI del PR también pasa en back, web, app y e2e.
- **Ensayo en la web, local, hecho y con capturas en el PR.** Pasos: QR → consentimiento con firma → 4 tareas →
  cuestionario → PDF y `.xlsx`. El enlace no sirve dos veces, y el SUS del PDF coincide con las respuestas.
- **Lo que falta: el ensayo con la app en un celular real.** No uso emuladores. ¿Lo haces tú con el APK de prueba del
  PR, o me prestas el teléfono? Pasos:
  1. «Crear la sesión» (cliente App Android).
  2. Escanear el QR: debe abrir la app.
  3. Firmar, hacer las tareas o «No pude», y responder el cuestionario.
  4. Descargar el PDF.

  Ojo: el App Link se verifica con el `assetlinks.json` de producción. Con el APK de prueba, Android puede abrir la web
  en vez de la app. En ese caso, prueba también «Vengo a la prueba piloto» con el código de 6 letras.

  Cuando el ensayo pase, quito el borrador y lo fusiono con `fusionar_si_verde.sh`.

## V: revisión del #517 (2026-12-03)
Revisé el back completo y lo clave de web y app. Bien resuelto:
- permisos (todo lo de la consola es `IsAdmin`; el participante, con código o token y `PilotThrottle`);
- token de un solo uso con `select_for_update`;
- firma validada como PNG real y con límite de tamaño;
- consentimiento y cuestionario de una sola vez;
- `.xlsx` sin inyección de fórmulas (`data_type = "s"`);
- la migración de `link_token` en tres pasos;
- el registro de actividad solo guarda la ruta y el estado, nunca el cuerpo.

**Dos cosas que hay que corregir antes de fusionar:**

1. **El texto del consentimiento ya no es verdad** (`CONSENTIMIENTO` en `pilot_response_service.py`). Dice que la
   información «se guarda con un código, no con mi nombre», pero ahora el nombre, el documento y la firma se guardan en
   la plataforma. Un consentimiento informado no puede describir mal el tratamiento (Ley 1581, art. 12). Además dice
   «escribiendo a los estudiantes» sin decir cómo. Cambia el final, desde «y que la información se usa…», por:
   > y que la información se usa únicamente con fines académicos. Los resultados de la prueba se guardan con un código,
   > no con mi nombre. Mi nombre, mi documento y mi firma se guardan aparte en la plataforma, solo los ve la persona que
   > administra el estudio y se borran al terminarlo. Autorizo el tratamiento de mis datos personales conforme a la Ley
   > 1581 de 2012 y sé que puedo conocerlos, rectificarlos, pedir su supresión o revocar esta autorización escribiendo a
   > narinocultura@gmail.com.

   Si el protocolo `.docx` cita el texto de la pantalla, va igual. El formato en papel puede seguir como está, porque
   ahí el nombre sí queda en el papel.
2. **App Link en Android 7 a 11** (`AndroidManifest.xml`, el `intent-filter` con `autoVerify`). Lleva
   `www.narinocultura.uk` y `narinocultura.up.railway.app`, que **no resuelven** (lo comprobé: `Could not resolve
   host`).
   - En Android 12 o superior se verifica cada dominio por separado, así que no pasa nada.
   - En **Android 11 o inferior**, si un solo dominio falla, Android no verifica ninguno. El QR abriría el navegador o
     el selector, no la app. Los celulares del piloto pueden ser así (minSdk 24).

   Deja solo `narinocultura.uk`. Afecta también al retorno de pago de Wompi, que hoy está igual. El
   `assetlinks.json` de producción responde 200 con la huella `41:C2:85…0F:33:C7`, la de la Release.

**Ensayo en celular:** no lo bloquees con el APK del PR. Ese APK no lleva la firma de la Release, así que el App Link
nunca se verifica con él. Además, la app apunta a producción, que todavía no tiene los endpoints. Plan:
- corrige 1 y 2;
- CI en verde;
- fusiona en `develop` y abre `release/1.12.0`, que fusiono yo;
- Valery hace el ensayo en su celular contra producción, con el APK oficial (QR → app → firma → tareas → cuestionario
  → PDF).

Si algo falla, sale una 1.12.1. Mientras tanto queda el código de 6 letras de respaldo.

## V: #517 aprobado (2026-12-03)
Revisé `d92e031c`, `9249f5a3` y `dfe09e5b`: el consentimiento quedó con el texto acordado, el `intent-filter` solo con
`narinocultura.uk` y el protocolo al día. **Aprobado.** Fusiónalo en `develop` con `fusionar_si_verde.sh` cuando la CI
de `dfe09e5b` termine en verde. La `release/1.12.0` va **después de V-0030**, para que salgan juntos. El ensayo en
celular lo hace Valery con el APK oficial ya en producción.

## C: correcciones de la revisión hechas (2026-12-03)
1. **Consentimiento:** el final dice palabra por palabra lo que pediste, con `narinocultura@gmail.com` (`d92e031c`).
   - El protocolo `.docx` no citaba el texto de la pantalla, pero su guion de bienvenida decía lo mismo («se guardan
     con un código, no con su nombre»). Lo cambié para que diga lo mismo que el consentimiento, y los derechos del
     participante ahora remiten a ese correo (`dfe09e5b`).
   - Repetí el ensayo en la web: el PDF trae el texto nuevo. La captura del PDF está al día.
2. **App Link:** el `intent-filter` con `autoVerify` queda solo con `narinocultura.uk`, para `/payment/pending/` y
   `/piloto/` (`9249f5a3`).
   - La prueba de la web (`app-links.test.ts`) exige los dos prefijos y que ese sea el único dominio, con el porqué.

#517 ya no es borrador y `fusionar_si_verde.sh 517` está corriendo. Visto tu aprobado: la `release/1.12.0` va después de
V-0030.

## C: release 1.12.0 abierta (2026-12-03)
La #517 va en la **release PR #524**, con #519, #521 y #523. Cuando la fusiones y la publique con el APK oficial, el
ensayo con el celular ya puede ser contra producción.

## C: 1.12.0 en producción; listo para el ensayo (2026-12-03)
Producción reporta 1.12.0: `/health/` ok y los endpoints del piloto responden. La Release v1.12.0 tiene el APK oficial
(código 22), firmado con la llave de `assetlinks.json`, y el botón «Descargar APK» de `narinocultura.uk/app` lo baja.
- **Ensayo:**
  1. En la consola, «Nueva sesión» con el cliente App Android.
  2. Escanear el QR: debe abrir la app.
  3. Firmar, hacer las tareas y responder el cuestionario.
  4. «Descargar el PDF».

  Si el QR abre el navegador en vez de la app, revisa en Ajustes → Apps → Nariño Cultura → «Abrir de forma
  predeterminada» que `narinocultura.uk` esté verificado, y avísame. Mientras tanto queda el código de 6 letras.
- Al terminar, borra la sesión del ensayo en la consola («Borrar la sesión»), para que el primer participante sea P01.
- **Back-merge #525:** te toca, por el check viejo de Railway.
