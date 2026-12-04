/**
 * V-0037 (G): los Términos y condiciones y la Política de privacidad. Los mensajes son los del backend
 * (`apps/users/serializers.py` y `services/aceptacion_legal.py`).
 */
export const ACEPTAR_PRIVACIDAD = 'Marca la casilla de la Política de privacidad para continuar.'
export const ACEPTAR_TERMINOS = 'Marca la casilla de los Términos y condiciones para continuar.'
/** El código del 400 cuando la cuenta debe aceptar las versiones vigentes antes de comprar, pujar o vender */
export const CODIGO_POR_ACEPTAR = 'legal_pending'
/**
 * Lo que dice la pantalla que hizo la acción cuando recibe `legal_pending`. El `detail` del backend es para las apps
 * anteriores, que no tienen «Actualizamos los términos y la política»; aquí esa ventana ya se abrió.
 */
export const ACEPTA_PARA_CONTINUAR = 'Acepta los términos y la política para continuar.'
