# Inteligencia artificial y tratamiento de datos

## Qué envía el backend

Las funciones de IA llaman desde Django, por HTTPS, a las API de Google Gemini o Groq. La selección y el orden dependen de `AI_PROVIDERS`; el valor predeterminado del código es `groq,gemini`. Las imágenes de afiches requieren Gemini. Si ningún proveedor responde, se usan reglas locales para las funciones que tienen respaldo.

Según la función, el contenido enviado puede incluir:

- mensajes del asistente y los turnos de conversación que el servidor conserva temporalmente en caché por hasta una hora;
- título, técnica, material, dimensiones y descripción de una obra para proponer etiquetas y una descripción;
- el texto de una búsqueda libre de músicos;
- el texto extraído y la imagen del afiche para proponer datos de un evento.

El backend no agrega deliberadamente el correo, teléfono o identificador de cuenta a esas solicitudes. El texto libre y los archivos sí pueden contener datos personales si quien los envía los incluye. La política pública debe explicar esta posibilidad y recomendar que no se ingresen datos sensibles ni datos personales de terceros.

## Condiciones de los proveedores

El tratamiento del contenido por los proveedores está sujeto a sus condiciones y a la modalidad de cuenta/API usada. La documentación de Google indica que el contenido de la capa gratuita de Gemini API puede usarse para mejorar sus productos y que el contenido de la capa pagada no se usa para ese fin. El repositorio no permite verificar qué modalidad, credenciales o condiciones están activas en Railway.

Antes de producción institucional, la persona responsable de la cuenta debe confirmar y registrar qué proveedores, modelos, planes y condiciones están activos en cada entorno. No se debe prometer que los proveedores no conservan ni usan contenido para mejorar sus servicios sin evidencia de la modalidad contratada y una revisión de sus términos vigentes. Las reglas de respaldo locales no envían la solicitud a un proveedor cuando este no responde; un error de proveedor podría, sin embargo, ocurrir después de haber recibido la solicitud.

## Controles mínimos de operación

- Mantener las llaves de proveedores solo en variables secretas del backend; nunca en web, app, logs ni respuestas de API.
- Limitar longitud y tamaño de solicitudes, controlar cuotas y configurar alertas de consumo.
- Revisar cambios de proveedores, modelos, ubicación y términos antes de alterar `AI_PROVIDERS` o el entorno de producción.
- No enviar a los modelos datos innecesarios de cuenta, pagos o autenticación.
- Revisar las salidas generadas antes de publicar una descripción o usar datos extraídos de un afiche; pueden ser inexactas.
- Actualizar esta política y recabar la aceptación que corresponda antes de ampliar los datos enviados o cambiar materialmente la finalidad.

