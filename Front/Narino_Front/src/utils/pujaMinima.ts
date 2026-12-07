/**
 * La puja más baja que acepta una subasta (HU-27), con la misma regla del backend: el precio actual más el incremento
 * mínimo en porcentaje, redondeado hacia arriba al peso, y siempre al menos un peso más. Se calcula aquí para que la
 * sala la actualice con cada puja que llega por el WebSocket.
 */
export function pujaMinima(precioActual: number, incrementoPct: number): number {
  // toFixed corrige el ruido de los decimales (110250.00000000001 no debe subir a 110251)
  const subida = Math.ceil(Number(((precioActual * (100 + incrementoPct)) / 100).toFixed(6)))
  return Math.max(subida, Math.floor(precioActual) + 1)
}
