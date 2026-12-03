# Fondos de la carrera, por capas

**Qué es:** el fondo del juego de carrera. La ovejita corre de izquierda a
derecha por un camino y salta obstáculos, mientras el fondo se desliza
detrás y se repite. Cada fondo se arma con 3 capas apiladas: **cielo**
(atrás), **fondo** (el paisaje lejano) y **base** (el camino donde pisa).

**Cómo se pide:** cada pedido a GPT trae **una capa de dos escenas**: una
imagen de **1536×1024** con dos franjas iguales de 1536×512, una arriba y otra
abajo. Así cada franja sale grande y no hay que recortar nada a mano.

**Forma más simple (la que se usa):** una carpeta por escena con
`cielo.png`, `fondo.png` y `base.png` (ej.: `diluvio/`). Cada capa puede ser
una franja larga de cualquier tamaño; la base puede ser un tramo corto, que se
repite. Si todavía no hay base propia, sirve una de
`assets/juegos/viaje/base-*.png`. Qué fondo sale en cada zona se elige en
`zonas.json` (con respaldo mientras falte el propio).

**Dónde se sube (forma de a dos escenas):** en esta carpeta, con el nombre exacto de la tabla. Al
subir, la tarea Contenido parte cada imagen por la mitad, apila las tres
capas, guarda el fondo en `assets/juegos/fondos/carrera-<escena>.png` y lo suma
a `juegos.json`. Todo sin compilar.

**Adjuntar en cada pedido:** `referencia/carrera-eden.webp` (estilo) y el
ejemplo de la capa que se pide: `referencia/cielo-dia.jpg`,
`referencia/fondo-aldea.png` o `referencia/base-aldea.png`.
Conviene pedir las tres capas de un par en el mismo chat para que combinen.

---

## Texto base (pegar al principio de cada pedido)

> Esto es UNA CAPA de un fondo para un juego infantil cristiano de carrera: una ovejita corre de izquierda a derecha por un camino y salta obstáculos; el fondo se desliza detrás y se repite sin fin. Haz una imagen de 1536×1024 con DOS franjas horizontales iguales de 1536×512, una arriba y otra abajo, pegadas, sin borde ni línea entre ellas: cada franja es una escena distinta. Mismo estilo que las imágenes adjuntas: ilustración cartoon tierna, colores suaves, contornos suaves. Sin personajes, sin animales y sin texto. Cada franja tiene que poder repetirse de izquierda a derecha sin que se note la unión (el borde izquierdo empalma con el derecho).

## Lo que va según la capa (pegar después del texto base)

- **CIELO:** Capa CIELO: solo el cielo, llenando toda la franja de borde a borde. Nada de suelo, montañas, árboles ni edificios. Sin transparencia.
- **FONDO:** Capa FONDO: solo el paisaje lejano, en la mitad de abajo de cada franja y llegando hasta su borde inferior. Todo lo de arriba, donde iría el cielo, completamente TRANSPARENTE. PNG con fondo transparente.
- **BASE:** Capa BASE: solo el camino plano, ocupando el 25 % de abajo de cada franja, con el borde de arriba parejo y horizontal (ahí pisa la ovejita), con plantitas o piedritas chiquitas en el borde que no tapen el camino. Todo lo demás completamente TRANSPARENTE. PNG con fondo transparente.

---

## Los 9 pedidos

### Par 1: diluvio (arriba) y Egipto (abajo)

| Archivo | Lo que va en la franja de arriba / la de abajo |
|---|---|
| `cielo-diluvio-egipto.png` | Arriba: cielo celeste recién lavado después de la lluvia, nubes blancas que se van y un arcoíris grande. / Abajo: cielo cálido de Egipto, dorado y naranja suave, casi sin nubes, sol bajo. |
| `fondo-diluvio-egipto.png` | Arriba: colinas verdes mojadas que brillan, el arca de Noé chiquita a lo lejos sobre un monte. / Abajo: la orilla del río Nilo con juncos y palmeras, y pirámides a lo lejos. |
| `base-diluvio-egipto.png` | Arriba: camino de tierra húmeda con charquitos y pasto verde en el borde. / Abajo: camino de arena clara con juncos chiquitos al borde. |

### Par 2: Sinaí (arriba) y Jericó (abajo)

| Archivo | Lo que va en la franja de arriba / la de abajo |
|---|---|
| `cielo-sinai-jerico.png` | Arriba: cielo de montaña, celeste con nubes grandes y algo grises arriba. / Abajo: cielo azul limpio con pocas nubes blancas. |
| `fondo-sinai-jerico.png` | Arriba: un monte rocoso alto y rojizo con nubes en la cima, carpas chiquitas al pie a lo lejos. / Abajo: las murallas de piedra de Jericó a lo lejos, con palmeras de dátiles delante. |
| `base-sinai-jerico.png` | Arriba: camino de piedra y tierra rojiza con piedritas al borde. / Abajo: camino de tierra clara con pasto seco al borde. |

### Par 3: Belén de noche (arriba) y la Pascua (abajo)

| Archivo | Lo que va en la franja de arriba / la de abajo |
|---|---|
| `cielo-belen-pascua.png` | Arriba: cielo de noche azul suave (que se vea bien, no muy oscuro) lleno de estrellas, con la estrella de Belén grande y brillante. / Abajo: cielo de amanecer, rosado y dorado, con nubecitas iluminadas. |
| `fondo-belen-pascua.png` | Arriba: colinas con campos de pastores de noche y las casitas de Belén con ventanas iluminadas a lo lejos. / Abajo: un jardín con olivos y flores, y la tumba de piedra abierta a lo lejos con su piedra corrida. |
| `base-belen-pascua.png` | Arriba: camino de tierra de noche, con pasto azulado al borde. / Abajo: camino de jardín con florcitas al borde. |
