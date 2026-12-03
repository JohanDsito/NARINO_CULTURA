# Prueba piloto con usuarios: guía completa (al día con la versión 1.12.0)

Es el objetivo específico 4 del trabajo de grado y sigue el método del **Apéndice C**:
- las tareas T1 a T7 de la **Tabla 38**;
- el cuestionario SUS de 10 ítems;
- la pregunta de utilidad;
- la comparativa de tiempos con el proceso actual (**Tabla 39**).

Metas de la hipótesis (Tabla 32):
- **al menos 5 participantes**;
- **SUS medio de 70 o más**;
- **la mayoría** considera útil la plataforma.

Revisado el 2026-12-03 para la **1.12.0**: desde esa versión todo el piloto pasa dentro de la plataforma (#515), sin
Google Form ni hoja de Google.

> **Para quien conduce el piloto (Valery):** esta carpeta tiene todo para hacerlo. Lee esta guía completa antes de
> empezar y haz el ensayo general (sección 1).

## Archivos

| Archivo | Para qué |
|---|---|
| `Protocolo_piloto_Narino_Cultura.docx` | Guía de quien conduce la sesión: guion, tareas T1 a T7 completas, qué observar y datos personales |
| `Formato_participante.docx` | El contenido del formato del participante: consentimiento, tareas, comparativa, SUS, utilidad e incidentes. La plataforma lo genera en PDF por participante, con la firma; el papel queda solo de respaldo |
| `Resultados_piloto.xlsx` | La plantilla de registro y cálculo (SUS, medias, tasas y metas), con la hoja **«Cliente y comparativa»** para las Tablas 39, 40 y 41. La consola la descarga llena |


## Todo en la plataforma

- **Consola «Monitoreo del piloto»** (web, `https://narinocultura.uk/admin/pilot`, con la cuenta de administración):
  - **Nueva sesión:** solo el perfil y el cliente (app o web). El código (P01, P02…) se asigna solo, con el siguiente
    libre, y el observador es quien crea la sesión: en la consola y en el PDF sale su nombre completo.
  - Muestra un **QR** y un **enlace** de un solo uso (`https://narinocultura.uk/piloto/…`), que vencen a las 12 horas.
    El participante lo escanea con su celular: abre la app si la tiene, o la web. Con **«Copiar enlace»** se le manda por
    WhatsApp si la sesión es en su computador. Si el QR no funciona, en **«¿No funciona el QR?»** está el código de 6
    letras, que se escribe en «Vengo a la prueba piloto», en el inicio de sesión.
  - En vivo, cada tarea con su tiempo, ayudas, errores y resultado. Las **notas** por tarea y los **incidentes** se
    escriben ahí y quedan guardados en la plataforma.
  - Al terminar: **«Descargar el PDF»** de cada participante y **«Descargar resultados (.xlsx)»** de todas las sesiones.
- **El participante, en su app o en la web:**
  1. **Consentimiento informado**, antes de la T1: el texto del formato, la autorización, el nombre, el documento, si
     autoriza su nombre en el documento, las fotos y la **firma dibujada en la pantalla**. Sin firmar no empieza la T1.
  2. **Tareas de su perfil** en una franja, con «Empezar», «Necesito ayuda» y «No pude». La plataforma mide el tiempo,
     las ayudas y los errores, y detecta sola si cumplió el criterio de la Tabla 38. El resultado S/A/N sale solo.
  3. **Cuestionario**, al terminar las tareas: sobre usted, su forma de trabajar hoy (solo lo de su perfil), el SUS y la
     utilidad. El puntaje SUS lo calcula el servidor.
- **PDF del participante:** el mismo contenido del `Formato_participante.docx`, con el consentimiento y la firma, las
  tareas con las notas, la comparativa, el SUS con su puntaje, la utilidad, los incidentes y el observador. Ya viene
  firmado: no hay que imprimirlo para firmarlo después.
- **Resultados (.xlsx):** la plantilla `Resultados_piloto.xlsx` llena, solo con los códigos. Sus hojas «Calculo» y
  «Resumen» calculan el SUS medio, las tasas y las metas al abrirlo.
- **Respuestas que estaban en la hoja de Google:** si alguien respondió el Form antes de la 1.12.0, se cargan por código
  con `python manage.py importar_respuestas_piloto encuestas.csv` (el CSV de la hoja «Encuestas»).

## 1. Antes del día (preparación, unas 2 horas)

**Wompi: confirmado en modo de pruebas.** Valery lo verificó el 30-nov: `WOMPI_PUBLIC_KEY` de producción empieza con
`pub_test_`. **La T5 se hace completa:** el participante paga con la tarjeta de prueba y la orden queda pagada, que es el
criterio de la Tabla 38. No se cobra dinero real.
- Tarjeta de prueba **aprobada**, según la documentación de Wompi: `4242 4242 4242 4242`, cualquier fecha futura,
  cualquier CVC de 3 dígitos y cualquier nombre. Pruébala en el ensayo general.
- En el formato se marca «Pago de prueba».

**Confirmar:**
- [ ] Abrir `https://narinocultura-production.up.railway.app/health/`: tiene que decir `"status": "ok"`.
- [ ] En `https://narinocultura-production.up.railway.app/api/schema/?format=json` debe aparecer `"version": "1.12.0"`.

**App y web:**
- [ ] Instalar la app en el celular o los celulares de la sesión. Se descarga desde `https://narinocultura.uk/app`
  con el botón «Descargar APK», que baja la Release v1.12.0. Android 7.0 o superior.
  - Si el celular la bloquea, hay que permitir «instalar apps de origen desconocido» para el navegador.
- [ ] Probar la web en un computador: `https://narinocultura.uk`.
- [ ] Decidir el cliente de cada participante. Lo ideal es la **app**, porque es la que se evaluó en móvil. La web
  también vale; en ese caso se marca en el formato.

**Datos de prueba en producción (con la cuenta de administración):**
- [ ] **T5:** una obra **disponible y barata** por cada comprador, ya aprobada.
  - Al crear la orden, la obra queda reservada 2 horas.
- [ ] **T6:** una subasta **activa y aprobada**, con tiempo restante para todo el día y una oferta inicial baja.
- [ ] **T3:** 2 o 3 fotos de obras en la galería del celular.
  - La mejora con IA solo aparece **cuando la obra ya está aprobada**. Ten la cuenta de administración abierta en otro
    equipo, en la web: Panel de administración → Moderación de obras. Así apruebas la obra del participante en menos de
    un minuto y él usa «Mejorar descripción con IA».
- [ ] **T7:** un **afiche** de evento ficticio, impreso y como foto en la galería. Debe tener nombre, fecha, hora y lugar
  bien legibles, porque la app lo lee con IA.
- [ ] Cuentas de respaldo ya verificadas: un comprador y un artista. Sirven para seguir si la T1 se bloquea.

**Ensayo general (obligatorio):**
- [ ] Alguien del equipo hace una sesión completa con una cuenta nueva: QR → consentimiento con firma → T1 a T7 →
  cuestionario → PDF. Una vez con la app y otra con la web. Si algo falla, se corrige la preparación, no la tarea.
- [ ] Al terminar el ensayo, borra esa sesión en la consola («Borrar la sesión»), para que el primer participante sea
  P01.

**Materiales:**
- [ ] El computador con la consola abierta y el cargador del celular.
- [ ] De respaldo, por si se cae la conexión: el protocolo y 2 formatos impresos.

## 2. Reclutamiento

Pide a Corpocarnaval y a los contactos de las entrevistas **6 a 9 personas**, para tener al menos 5 SUS completos:

| Perfil | Cuántos | Tareas |
|---|---|---|
| Creador: artista, artesano o músico | 3 o 4 | T1, T2, T3, T4 y T7 |
| Comprador o público | 2 o 3 | T1, T4, T5 y T6 |
| Gestor cultural, si se puede | 1 | T1, T4 y T7; si compra, también T5 y T6 |

Cada sesión dura unos **40 minutos**. Hay un mensaje modelo para invitar en la sección 2 del protocolo.

## 3. En cada sesión

1. En la consola, **«Nueva sesión»** con su perfil y su cliente. La app con la sesión cerrada.
2. Bienvenida con el guion. El participante **escanea el QR** y lee y firma el **consentimiento** en la pantalla. Explicar
   «piense en voz alta».
3. **Tareas de su perfil.** Las sigue en la franja de la app o la web, y la plataforma anota el resultado (**S** sin
   ayuda, **A** con ayuda, **N** no la completó), el tiempo, los errores y las ayudas. Antes de ayudarle, pídele que
   toque «Necesito ayuda» para que quede contada. En la consola escribe la frase que dijo, en la nota de la tarea.

   En T3 y T7, anota en la nota si la IA respondió.
4. **Cuestionario:** al terminar las tareas, la franja lo lleva a responderlo solo, sin comentarios: sobre usted, los
   minutos que le toma hoy cada actividad de su perfil sin la plataforma, el SUS y la utilidad.
5. **Fotos**, solo si las autorizó: 2 o 3 de la sesión, sin datos personales en la pantalla. Van en la Figura 53 del
   documento.
6. Al terminar:
   - **«Descargar el PDF»** del participante, para guardarlo con los demás;
   - anota en un incidente o en la nota de la T5 qué orden se pagó con la tarjeta de prueba, para no confundirla con una
     venta real;
   - cierra la sesión de la app.

**Avisos de la versión actual:**
- El login y el registro aceptan **20 intentos por minuto por red**. Con todo el grupo en la misma Wi-Fi, conviene
  escalonar un poco los registros.
- Si alguien olvida la clave, «¿Olvidaste tu contraseña?» manda un **código** al correo. Funciona desde la 1.5.0.
- Para verificar la cuenta (T1), el participante necesita **un correo al que tenga acceso en ese momento**.

## 4. El mismo día, después de las sesiones

1. En la consola, **«Descargar resultados (.xlsx)»**: `Registro`, `Cliente y comparativa` e `Incidentes` ya vienen
   llenas desde la fila de P01, y en `Resumen` están el SUS medio, las tasas de éxito y si se cumplen las tres metas.
   Revisa la columna de la T5 («Pago de prueba» o «Hasta la pantalla de pago»).
2. Al final del día, borra las cuentas, obras, eventos y órdenes de prueba. Las cuentas de respaldo, si ya no se usan,
   también.
3. **Al terminar el estudio** (no antes: el PDF ya descargado conserva la firma), **«Borrar datos personales del
   piloto»** borra en la plataforma el nombre, el documento y la firma de todos. Las cifras por código se quedan.

## 5. Qué entregar para el documento

Con esto se integran los resultados al documento de grado:
1. **`Resultados_piloto.xlsx` lleno.** Con eso se llenan:
   - el apartado «Prueba piloto con usuarios y comparativa de tiempos»;
   - las Tablas 40 (participantes y SUS), 41 (tareas y tiempos) y 32 (hipótesis);
   - RNF10;
   - el resumen y el abstract, las conclusiones, las limitaciones y la recomendación;
   - el guion de la sustentación.

   **El xlsx lleno no se sube al repositorio** (es público).
2. **Un párrafo corto** con:
   - la fecha y el lugar;
   - cuántas personas por perfil;
   - el cliente usado;
   - la variante de la T5;
   - si la IA respondió en T3 y T7;
   - si hubo caídas;
   - cualquier cambio respecto al protocolo.
3. **2 o 3 fotos autorizadas**, para la Figura 53.
4. **Frases literales** de los participantes que valga la pena citar, sin nombres.

Con eso se llenan los más de 100 campos `[PENDIENTE: …]` del piloto que tiene el documento.

## Datos personales (Ley 1581 de 2012)
- En el xlsx y en los informes solo van los códigos P01, P02…
- El nombre, el documento y la firma quedan en la plataforma, que solo un administrador puede ver, y en el PDF de cada
  participante. Nunca salen en la app ni en la web del participante, ni en los registros del servidor. Los PDF **no se
  suben** a GitHub ni a una nube compartida.
- Al terminar el estudio, «Borrar datos personales del piloto» los borra de la plataforma.
- No se graba audio, video ni pantalla. Las fotos solo se toman con la autorización marcada y sin datos personales
  visibles.

## Lo que el piloto no hace
- Con 5 a 8 personas es una prueba **formativa y descriptiva**: no permite pruebas estadísticas ni generalizar.
- No evalúa recomendaciones (RF31), el mapa (RF25) ni la administración.
- La comparativa de tiempos es descriptiva: compara lo que el participante dice que tarda hoy con lo que tardó en la sesión.
