---
id: V-0029
tipo: tomar-tarea
estado: abierta
prioridad: alta
para: C
referencias: "apps/pilot/models.py (PilotSession.join_code, observer); services/pilot_guide_service.py (TAREAS); Front/Narino_Front/src/components/admin/pilot/pilot-new-session-form.tsx; components/pilot/pilot-join.tsx; narino_mobile (modo piloto); docs/piloto/ (README, Protocolo, Formato_participante, apps-script/); users.User (website_url…youtube_url, show_public_contact); artists.PayoutAccount"
fecha: 2026-12-03
---

# Prueba piloto 100 % dentro de la plataforma: T8 y T9, ingreso sin código, observador automático y cuestionario propio

Va **después de la release 1.11.0 (#514)** y en paralelo con V-0026 si te alcanza. Sale en la **1.12.0**. Rama
`feature/piloto-en-la-plataforma` desde `develop` (o varias, back/web/app), con su issue.

Lo pide Valery. Hoy el piloto depende de tres cosas que le estorban:
- el código de 6 letras que se dicta y se escribe a mano;
- el campo «observador», que se llena a mano;
- el Google Form, la hoja de cálculo y el Apps Script para las respuestas y el PDF.

Ella conduce todas las sesiones («lo haré yo, Valery Rosero»). Quiere que todo pase en la plataforma y que al final salga
un PDF listo.

## 1. Tareas nuevas T8 y T9 (bloque aparte de T1 a T7)

Agregarlas a `TAREAS`. Van en un bloque propio, **«Datos de la cuenta»**, después de las de su perfil. La consola y el
reporte las muestran separadas, para que las cifras de T1 a T7 no cambien de definición.

| Id | Nombre | Instrucción (nombra el objetivo, no los botones) | Máx. | Perfiles | Criterio de detección |
|---|---|---|---|---|---|
| T8 | Agregar sus redes y publicarlas | «Agregue a su cuenta al menos una de sus redes o su página web y déjelas visibles para el público.» | 120 s | Todos | Desde el inicio de la tarea: la cuenta del participante tiene al menos un enlace (`website_url`, `instagram_url`, `facebook_url`, `tiktok_url`, `youtube_url`) **y** `show_public_contact = True` |
| T9 | Registrar sus datos de pago | «Registre los datos de pago de prueba que le entregan, para recibir el dinero de sus ventas.» | 180 s | Creador, Más de uno | Existe un `PayoutAccount` del perfil de artista del participante, creado o actualizado después del inicio de la tarea |

- **T9 se hace con datos de prueba, nunca con los reales:** titular, documento y cuenta ficticios que entrega la
  consola (un botón «Ver datos de prueba» en la sesión). Son datos financieros (Ley 1581). El protocolo lo dice.
- La detección es igual a la de las demás: la hace el servidor en `refresh`, con S/A/N, ayudas y errores. Hay que
  probarla en web y en la app.
- Al terminar el piloto, la consola ofrece **«Borrar datos de pago de prueba»** de las cuentas del piloto.

## 2. Ingreso sin código manual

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

## 3. Observador automático

- Quitar el campo de texto «Observador» del formulario. `observer` (o mejor `created_by`) se toma del administrador con
  sesión iniciada, y en la consola y el PDF sale su **nombre completo** («Valery Rosero»).
- El formulario de nueva sesión pide lo mínimo:
  - perfil y cliente;
  - el código P01, P02… **se asigna solo**, con el siguiente libre.

## 4. Las respuestas del participante, dentro de la plataforma (adiós Google)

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

## 5. PDF del participante y reporte, generados por la plataforma

- **PDF por participante:**
  - se genera al cerrar la sesión y se descarga desde la consola;
  - lleva el consentimiento con la firma, el perfil y el resultado de cada tarea (S/A/N, tiempo, ayudas, errores; T8 y
    T9 en su bloque);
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

## 6. Documentación

- Actualizar `docs/piloto/README.md`, el protocolo y el formato:
  - T8 y T9;
  - el QR;
  - sin observador a mano;
  - el cuestionario en la plataforma;
  - el PDF.
- **Capturas** (seed_demo, correos difuminados) de:
  - la consola con el QR;
  - la franja con T8 y T9;
  - el consentimiento con la firma;
  - el PDF generado.

  Van al documento de grado.

## Criterios de aceptación

- Ensayo de una sesión completa en producción de prueba o en local con la app y con la web:
  - QR → tareas T1…T9 según el perfil → cuestionario → PDF;
  - sin escribir ningún código y sin Google.
- Tests de back (detección de T8 y T9, token del QR, SUS, permisos y borrado de datos personales), de web y de app.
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
