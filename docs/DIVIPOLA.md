# Departamentos y municipios (DIVIPOLA)

Las direcciones de entrega y el municipio desde el que despacha cada artista se eligen de la lista oficial de
departamentos y municipios de Colombia (V-0037). Con ella el servidor calcula la zona de un envío: el mismo municipio,
el resto del departamento o el resto del país.

| | |
|---|---|
| **Fuente** | Departamento Administrativo Nacional de Estadística (DANE), conjunto «DIVIPOLA- Códigos municipios», publicado en [datos.gov.co](https://www.datos.gov.co/d/gdxc-w37w) (identificador `gdxc-w37w`) |
| **Fecha de los datos** | 24 de enero de 2025 (la última actualización que publicó el DANE en ese conjunto) |
| **Contenido** | 33 departamentos y 1.122 municipios, áreas no municipalizadas e islas, con su código DIVIPOLA. Nariño tiene 64 |
| **Licencia** | [Creative Commons Atribución-CompartirIgual 4.0 Internacional](https://creativecommons.org/licenses/by-sa/4.0/legalcode). El archivo conserva esa licencia y su atribución; el resto del repositorio sigue con la licencia Apache 2.0 |
| **Archivo** | `Backend/narinocultura_backend/apps/shipping/data/divipola.json` |

## Qué cambia frente al original

- Solo se guardan el código y el nombre del departamento y del municipio. No se guardan el tipo de municipio ni las
  coordenadas.
- Los nombres se escriben como nombres propios para mostrarlos tal cual: «SAN ANDRÉS DE TUMACO» queda «San Andrés de
  Tumaco» y «BOGOTÁ, D.C.» queda «Bogotá, D.C.». El código no cambia.

## Cómo actualizarlo

```bash
cd Backend/narinocultura_backend
python manage.py actualizar_divipola
```

El comando descarga el conjunto, regenera el archivo y dice cuántos departamentos y municipios trae. Si la descarga
falla o llega vacía, no toca el archivo. El resultado se revisa y se sube en un PR, como cualquier cambio.

La web y la app no guardan una copia: la piden a `GET /api/v1/shipping/divipola/`, que es pública y se puede guardar
en caché un día.
