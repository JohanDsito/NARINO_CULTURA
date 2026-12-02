# Cuestionario, monitoreo y formato del participante (Google)

Con este script, el formato del participante se llena solo. Usa dos fuentes:
1. **El monitoreo:** lo que el observador registra en la consola «Monitoreo del piloto» de la web (`/admin/pilot`), con la confirmación de la plataforma tarea por tarea.
2. **La encuesta:** el cuestionario de Google que llena el participante al terminar (consentimiento, perfil, comparativa de tiempos, SUS y utilidad).

Cuando las dos tienen el mismo código (P01, P02…), el script:
- llena las hojas `Registro`, `Cliente y comparativa` e `Incidentes`, con las mismas columnas de `Resultados_piloto.xlsx`;
- arma el formato del participante solo con esos datos y lo guarda como PDF en una carpeta privada de Drive;
- se lo envía al participante por correo para que lo firme, con copia al equipo.

## Instalación (una sola vez, unos 10 minutos)

1. Con la cuenta del equipo (`narinocultura@gmail.com`), crea una **Hoja de cálculo de Google nueva** y no la compartas.
2. En la hoja, abre **Extensiones → Apps Script**:
   - borra el contenido de `Código.gs` y pega ahí `Codigo.gs`;
   - con **+ → Secuencia de comandos**, crea `Logica` y pega `Logica.gs`;
   - guarda con el ícono del disquete.
3. Vuelve a la hoja y recarga la página. Aparece el menú **Piloto → Configurar (una sola vez)**. Google pide permisos: acepta con la cuenta del equipo.
   - Si dice «Google no ha verificado esta aplicación», elige **Configuración avanzada → Ir a … (no seguro)**. El script es del equipo.
4. El aviso muestra el **enlace del cuestionario** y la **clave de envío**. Guárdalos.
5. En Apps Script, elige **Implementar → Nueva implementación**:
   - tipo **Aplicación web**;
   - ejecutar como **Yo**;
   - acceso **Cualquier usuario**;
   - **Implementar**, y copia la **URL** que termina en `/exec`.
6. En la web, con la cuenta de administración, abre **Panel → Monitoreo del piloto → Conexión con la hoja de Google**. Pega la URL y la clave de envío. Quedan guardadas en ese navegador.
7. **Ensayo general:**
   - haz una sesión de prueba con el código P99: en la consola, «Verificar en la plataforma» y luego «Enviar a la hoja»;
   - responde el cuestionario con el mismo código y un correo tuyo;
   - en uno o dos minutos te llega el formato en PDF;
   - borra después las filas de P99 de todas las hojas.

## El día del piloto

Por participante:
1. **En la consola:**
   - escribe el código, el observador, el correo de la cuenta que va a usar, el perfil y el cliente;
   - pulsa **Iniciar la sesión**.
2. **Por cada tarea:**
   - **Iniciar** cuando termina de leer la instrucción y **Terminar** al cumplirse el criterio;
   - el resultado (S, A o N), los errores, las ayudas y una nota;
   - si pasa del tiempo máximo, la consola lo avisa: márcala N.
3. **Incidentes:** se anotan con su tarea, módulo y severidad.
4. **Al terminar:**
   - **Verificar en la plataforma** muestra si la cuenta cumplió cada criterio y a qué hora. Revisa lo que no coincida con lo que anotaste;
   - **Enviar a la hoja**.
5. **El participante abre el cuestionario** en su celular (o en el del equipo), con su código. Al enviarlo le llega su formato para firmar.
6. **El formato firmado** vuelve por correo. Guárdalo en la carpeta de Drive del piloto, junto al PDF que generó el script.

Si algo falla al enviar, **Descargar la sesión (JSON)** guarda una copia en el computador.

Para corregir y volver a enviar:
- corrige la sesión en la consola y envíala de nuevo;
- en la hoja, usa **Piloto → Volver a generar el formato de un código**.

## Datos personales (Ley 1581 de 2012)

- **Nombre, documento y correo:** solo están en la hoja `Encuestas` y en el formato de cada persona. La hoja y la carpeta son privadas de la cuenta del equipo: no se comparten.
- **Las hojas que van al Excel** (`Registro`, `Cliente y comparativa`, `Incidentes`) llevan solo el código, como pide la guía.
- **La consola** guarda la sesión solo en el navegador del observador hasta enviarla. El backend no guarda nada del piloto: solo responde si la cuenta cumplió cada tarea.
- **El cuestionario** muestra el consentimiento completo antes de pedir datos, y sin aceptarlo no se puede enviar.
- **Al terminar el estudio:** se borran la hoja `Encuestas` y los formatos que ya no hagan falta, como dice el consentimiento.

## Archivos

| Archivo | Qué hace |
|---|---|
| `Codigo.gs` | Crea el cuestionario y las hojas, recibe el monitoreo (`doPost`), guarda la encuesta y arma y envía el formato |
| `Logica.gs` | Cálculos sin servicios de Google: SUS, filas del Excel, variante de T5 y horas de Colombia. Lo prueban `Front/Narino_Front/src/pilot/apps-script*.test.ts` |
