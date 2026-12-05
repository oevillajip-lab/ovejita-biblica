# Diseño de pantallas: el molde de Ovi

Guía para que todas las pantallas se vean ordenadas y para que cambiar el
diseño no sea un lío. Complementa `guia-de-estilo.md` (colores, letras) y
las reglas de `core/ui/diseno.dart` (textos en una línea, tamaño común).

## Las cuatro reglas

1. **Todo entra en una pantalla.** El marco no hace scroll nunca. Si algo
   no entra, se achica (`AjustarAlto`) o se reparte (Expanded/Flexible).
   Las listas que de verdad son largas (libros, capítulos, miembros) se
   mueven solo dentro de su propio recuadro.
2. **Los botones importantes siempre a la vista.** «Siguiente», «Comer»,
   «Compartir»: fijos abajo, fuera de la parte que se achica.
3. **Sin espacios vacíos.** Si sobra lugar, las tarjetas y los dibujos se
   estiran; si sobra mucho, va `OvejitaPaseando` (la ovejita del jugador
   caminando). El servidor la prende o apaga.
4. **Niños y mayores con el mismo orden.** Cambian colores y bordes
   (niños: colores y contorno grueso; mayores: fondo blanco y dorado),
   nunca el lugar de las cosas.

## El molde

```
┌──────────────────────────────┐
│ arriba: perfil, nivel,       │  fijo
│ campanita, ajustes, puntos   │
├──────────────────────────────┤
│                              │
│ cuerpo: ocupa todo lo que    │  se adapta
│ sobra (sin scroll del marco) │
│                              │
├──────────────────────────────┤
│ barra de abajo (5 botones,   │  fija
│ el del medio grande)         │
└──────────────────────────────┘
```

Piezas (en `app/lib/core/ui/disposicion/`):

| Pieza | Para qué |
|---|---|
| `PantallaFija` | El molde: arriba, cuerpo que llena, barra abajo. |
| `AjustarAlto` | Achica su contenido entero si no entra (preguntas largas). |
| `BarraAbajo` | La barra fija, con numeritos y el botón del medio levantado. |
| `DisenoDatos` | Lee `assets/diseno/diseno.json` del servidor. |
| `FilaBotones` | Botones iguales en fila (ícono arriba, título abajo), llenan el ancho. |

Y en `features/mascot/`: `OvejitaPaseando` para rellenar un lugar y
`ListaConOvejita`, una lista que si queda corta pone la ovejita en el
hueco de abajo (Ajustes, Información, Guía).

## Cómo quedó cada pantalla

- **Inicio:** ovejita al centro con sus botones, Panza y barra de abajo.
- **¡Jugar!:** modos arriba (se achican), minijuegos llenan el resto.
- **Biblia:** queda con su diseño de lista (seguir leyendo, versión,
  progreso, Mi estudio, Buscar, Planes y los libros en dos columnas): el
  molde de botones en fila no se usa ahí por decisión de Ozz.
- **Rebaño:** tarjeta del rebaño, fila Mensajes / Invitar / Código / Salir
  y pestañas Retos / Miembros.
- **Trivia:** pregunta y opciones se achican; «Siguiente» fijo abajo.
- **Ajustes, Información, Guía:** listas sin huecos (`ListaConOvejita`).

## Qué se cambia sin compilar

`contenido/recursos/assets/diseno/diseno.json`:

- `inicio.izquierda` / `inicio.derecha`: los botones al costado de la
  ovejita, de arriba abajo.
- `barra`: la barra de abajo, de izquierda a derecha (`jugar` va grande).
- `inicio.arriba`: los botones chiquitos de arriba a la derecha, en orden
  (`ayuda`, `avisos`, `ajustes` o cualquier otro destino).
- `inicio.ocultar`: partes del inicio que no se muestran: `espigas`,
  `talentos`, `lamparas`, `panza`, `estante`.
- `botones.<id>`: `titulo`, `color` (azul, amarillo, naranja, verde,
  morado, rojo o `#RRGGBB`), `imagen` (un dibujo del contenido en lugar
  del ícono), `accion` (a dónde lleva: cualquier destino de «llevar a
  cualquier lugar», por ejemplo `tienda`, `zona:belen`, `enlace:https://…`)
  y `oculto: true` (no se muestra).
- Botón nuevo sin compilar: un id propio en `botones` con `titulo`,
  `imagen` y `accion`, y ponerlo en cualquier lista (costados, barra o
  arriba). Ejemplo: `"evento": {"titulo": "Navidad", "imagen":
  "assets/eventos/navidad.png", "accion": "zona:belen"}`.
- `relleno`: `ovejita_paseando` y `alto_minimo`.
- `barra_estilo`: cómo se ve la barra de abajo. `bloque` (un bloque del
  juego, por ejemplo `assets/juegos/honda/bloque-piedra-entero.png`, que se
  repite uno al lado del otro sin estirarse; `proporcion` = ancho/alto del
  dibujo, `filas` de 1 a 3), o `fondo` (un dibujo entero de la base), `con_nombre` (true: los
  dibujos de `botones.<id>.imagen` ya traen el nombre escrito y no va el
  texto debajo; un botón sin dibujo sigue con texto), `alto` y
  `alto_jugar` (tamaño de los dibujos), `latido` y `aro` (¡A jugar! late y
  tiene un aro de luz que gira). Al apretar, cada botón se achica y rebota.

Botones que la app conoce: armario, tesoros (el estante de tesoros), gestos, rebano, album, historias,
biblia, amigos, desafios, jugar, aventura, misiones, logros, avisos,
perfil, ajustes. Uno desconocido (sin `accion`) se saltea (así un archivo nuevo no rompe
una app vieja). La prueba `app/test/diseno_datos_test.dart` revisa que el
archivo solo nombre botones conocidos.

`contenido/recursos/assets/compartir/compartir.json`: el fondo de la imagen
para compartir un versículo (la marca repetida, opacidad, tamaños, giro).

## Agregar un destino nuevo (esto sí compila)

1. Sumarlo en `features/home/partes/destinos.dart` (título, ícono, color,
   qué abre).
2. Agregarlo a `_conocidos` en la prueba y a esta lista.
3. Desde ahí, ponerlo o sacarlo de cualquier lugar es solo el JSON.

## Pantalla nueva: lista de control

- [ ] Usa `PantallaFija` (o una Column con Expanded); nada de ListView en
      el marco.
- [ ] Probada en un teléfono chico: nada se sale ni queda tapado.
- [ ] Los botones de acción quedan fijos abajo.
- [ ] Los lugares grandes vacíos llevan `OvejitaPaseando` o se estiran.
- [ ] Textos con `TextoUnaLinea` / `TamanoComun`.

## Cambios solo para la app nueva (`nueva`)

`nueva` tiene la misma forma que el archivo (`barra`, `inicio`,
`barra_estilo`, ...) y la app que lo conoce lo pone encima del resto. La app
vieja no lo lee, así que se puede publicar sin esperar a que todos
actualicen: cada uno ve el diseño que su app sabe mostrar.
`barra_estilo.imagenes` da el dibujo (con su nombre adentro) de cada botón
de la barra, por id.
