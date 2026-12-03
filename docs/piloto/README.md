# Prueba piloto con usuarios: guía completa (al día con la versión 1.9.0)

Es el objetivo específico 4 del trabajo de grado y sigue el método del **Apéndice C**:
- las tareas T1 a T7 de la **Tabla 38**;
- el cuestionario SUS de 10 ítems;
- la pregunta de utilidad;
- la comparativa de tiempos con el proceso actual (**Tabla 39**).

Metas de la hipótesis (Tabla 32):
- **al menos 5 participantes**;
- **SUS medio de 70 o más**;
- **la mayoría** considera útil la plataforma.

Revisado el 2026-12-02, con producción en la **1.9.0**.

> **Para quien conduce el piloto (Johan):** esta carpeta tiene todo para hacerlo. Lee esta guía completa antes de
> empezar, haz el ensayo general (sección 1) y, al terminar, entrégale a Valery lo de la sección 5.

## Archivos

| Archivo | Para qué |
|---|---|
| `Protocolo_piloto_Narino_Cultura.docx` | Guía de quien conduce la sesión: guion, tareas T1 a T7 completas, qué anotar y datos personales |
| `Formato_participante.docx` | Una hoja doble cara por persona. Lleva el consentimiento, las tareas, el SUS, la utilidad y los incidentes. **Es nuevo** en esta versión: el cliente usado (app o web), los minutos que hoy le toma cada tarea sin la plataforma (para la comparativa) y la autorización de fotos. Imprimir 1 por persona y 2 de repuesto |
| `Resultados_piloto.xlsx` | Registro y cálculo (SUS, medias, tasas y metas). Tiene una hoja nueva, **«Cliente y comparativa»**, para las Tablas 39, 40 y 41 |


## Monitoreo, cuestionario y formato automáticos

Además del papel, el piloto se puede llevar en digital y con más precisión:
- **Consola «Monitoreo del piloto»** (web, `https://narinocultura.uk/admin/pilot`, con la cuenta de administración):
  - crea la sesión de cada participante y da el **código de ingreso** que se le dicta;
  - **prueba guiada:** el participante entra con ese código desde la app o la web («Vengo a la prueba piloto», en el inicio de sesión) y sigue las tareas en una franja. La plataforma mide el tiempo, las ayudas («Necesito ayuda») y los errores, y detecta sola si cumplió el criterio de cada tarea de la Tabla 38. El resultado S/A/N se calcula solo;
  - la consola lo muestra en vivo. El observador solo agrega notas e incidentes.
- **Cuestionario de Google** para el participante: consentimiento, perfil, comparativa de tiempos, SUS y utilidad.
- **Formato del participante automático:** con el monitoreo y el cuestionario del mismo código, se arma solo, se guarda en PDF y le llega al participante por correo para firmarlo. Además, las filas de `Registro`, `Cliente y comparativa` e `Incidentes` quedan listas para pegar en `Resultados_piloto.xlsx`.

La instalación y el paso a paso están en [`apps-script/README.md`](apps-script/README.md).

## 1. Antes del día (preparación, unas 2 horas)

**Wompi: confirmado en modo de pruebas.** Valery lo verificó el 30-nov: `WOMPI_PUBLIC_KEY` de producción empieza con
`pub_test_`. **La T5 se hace completa:** el participante paga con la tarjeta de prueba y la orden queda pagada, que es el
criterio de la Tabla 38. No se cobra dinero real.
- Tarjeta de prueba **aprobada**, según la documentación de Wompi: `4242 4242 4242 4242`, cualquier fecha futura,
  cualquier CVC de 3 dígitos y cualquier nombre. Pruébala en el ensayo general.
- En el formato se marca «Pago de prueba».

**Confirmar:**
- [ ] Abrir `https://narinocultura-production.up.railway.app/health/`: tiene que decir `"status": "ok"`.
- [ ] En `https://narinocultura-production.up.railway.app/api/schema/?format=json` debe aparecer `"version": "1.9.0"`.

**App y web:**
- [ ] Instalar la app en el celular o los celulares de la sesión. Se descarga desde `https://narinocultura.uk/app`
  con el botón «Descargar APK», que baja la Release v1.9.0. Android 7.0 o superior.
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
- [ ] Alguien del equipo hace T1 a T7 completas con cuentas nuevas y cronometra cada una. Si algo falla, se corrige la
  preparación, no la tarea.

**Materiales:**
- [ ] Imprimir el protocolo y los formatos.
- [ ] Llevar lápices, un cronómetro (el del celular sirve), una carpeta y el cargador del celular.

## 2. Reclutamiento

Pide a Corpocarnaval y a los contactos de las entrevistas **6 a 9 personas**, para tener al menos 5 SUS completos:

| Perfil | Cuántos | Tareas |
|---|---|---|
| Creador: artista, artesano o músico | 3 o 4 | T1, T2, T3, T4 y T7 |
| Comprador o público | 2 o 3 | T1, T4, T5 y T6 |
| Gestor cultural, si se puede | 1 | T1, T4 y T7; si compra, también T5 y T6 |

Cada sesión dura unos **40 minutos**. Hay un mensaje modelo para invitar en la sección 2 del protocolo.

## 3. En cada sesión

1. Formato impreso con su código (P01, P02…). La app con la sesión cerrada.
2. Bienvenida con el guion. **Consentimiento firmado**, con la autorización de fotos marcada.
3. Perfil y cliente usado (app o web). Explicar «piense en voz alta».
4. **Tareas de su perfil.** Con la prueba guiada, el participante las sigue en la app o en la web y la plataforma anota el
   resultado (**S** sin ayuda, **A** con ayuda, **N** no la completó), el tiempo, los errores y las ayudas. Antes de
   ayudarle, pídele que toque «Necesito ayuda» para que quede contada. El observador escribe la frase que dijo.

   En T3 y T7, anota si la IA respondió.
5. **Comparativa:** pregúntale cuántos minutos le toma **hoy, sin la plataforma**:
   - publicar una obra;
   - publicar un evento;
   - encontrar un músico;
   - vender una obra y registrar el pago.

   Pregunta solo lo que aplique a su perfil.
6. **SUS:** lo llena el participante solo, sin comentarios. Después vienen las dos preguntas de utilidad («¿le sería útil
   para su actividad?» y «¿la usaría?») y las preguntas abiertas.
7. **Fotos**, solo si las autorizó: 2 o 3 de la sesión, sin datos personales en la pantalla. Van en la Figura 53 del
   documento.
8. Al terminar:
   - anota qué orden de la T5 se pagó con la tarjeta de prueba, para no confundirla con una venta real;
   - cierra la sesión de la app.

**Avisos de la versión actual:**
- El login y el registro aceptan **20 intentos por minuto por red**. Con todo el grupo en la misma Wi-Fi, conviene
  escalonar un poco los registros.
- Si alguien olvida la clave, «¿Olvidaste tu contraseña?» manda un **código** al correo. Funciona desde la 1.5.0.
- Para verificar la cuenta (T1), el participante necesita **un correo al que tenga acceso en ese momento**.

## 4. El mismo día, después de las sesiones

1. **`Resultados_piloto.xlsx`:**
   - en `Registro`, vacía con Suprimir las filas grises de ejemplo (5 y 6). Luego llena una fila por participante, desde
     P01 en la fila 7;
   - en `Cliente y comparativa`, anota el cliente, los minutos de hoy y las columnas de T3, T5, T7 y fotos;
   - en `Incidentes`, anota los problemas, por módulo y gravedad;
   - en `Resumen` están el SUS medio, las tasas de éxito y si se cumplen las tres metas.
2. Al final del día, borra las cuentas, obras, eventos y órdenes de prueba. Las cuentas de respaldo, si ya no se usan,
   también.

## 5. Qué entregar para el documento

Entrégale esto a **Valery**, que integra los resultados al documento de grado:
1. **`Resultados_piloto.xlsx` lleno.** Con eso se llenan:
   - el apartado «Prueba piloto con usuarios y comparativa de tiempos»;
   - las Tablas 40 (participantes y SUS), 41 (tareas y tiempos) y 32 (hipótesis);
   - RNF10;
   - el resumen y el abstract, las conclusiones, las limitaciones y la recomendación;
   - el guion de la sustentación.

   **El xlsx lleno no se sube al repositorio** (es público): se le manda directamente a Valery.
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

Con eso Valery llena los más de 100 campos `[PENDIENTE: …]` del piloto que tiene el documento.

## Datos personales (Ley 1581 de 2012)
- En el xlsx y en los informes solo van los códigos P01, P02…
- El nombre y el documento quedan solo en la cara 1 del formato en papel, que se guarda en físico. **No se suben** a
  GitHub ni a una nube compartida.
- No se graba audio, video ni pantalla. Las fotos solo se toman con la autorización marcada y sin datos personales
  visibles.

## Lo que el piloto no hace
- Con 5 a 8 personas es una prueba **formativa y descriptiva**: no permite pruebas estadísticas ni generalizar.
- No evalúa recomendaciones (RF31), el mapa (RF25) ni la administración.
- La comparativa de tiempos es descriptiva: compara lo que el participante dice que tarda hoy con lo que tardó en la sesión.
