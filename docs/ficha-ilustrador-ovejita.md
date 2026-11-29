# Ficha para el ilustrador: ovejita y ovejito

Referencia aprobada: [`app/assets/characters/ovejita/referencia/propuesta-ovejita-y-ovejito-v1.jpg`](../app/assets/characters/ovejita/referencia/propuesta-ovejita-y-ovejito-v1.jpg)

Dos variantes que el jugador elige al crear su personaje:

- **Ovejita:** pestañas, mejillas rosadas, lana redondeada en la cabeza.
- **Ovejito:** cejas, mechón de lana despeinado arriba.

Mismo cuerpo, mismas proporciones y mismas piezas, para que las animaciones y los accesorios sirvan para los dos.

## Estilo (mantener el de la referencia)

- Contorno marrón oscuro, grueso y redondeado.
- Colores planos con una sola sombra suave.
- Cabeza grande, cuerpo de lana corto, brazos y piernas simples.
- Vista frontal. Más adelante, una vista de tres cuartos para caminar.

## Formato de entrega

- **SVG** (vectorial), un archivo por pieza, sobre fondo transparente.
- Además, un archivo maestro con todas las piezas en capas con nombre (Figma, Illustrator o Affinity).
- Lienzo común de 1024 × 1024 px, con las piezas en su posición final, para que se arme sola al importarla.

## Piezas separadas

| Pieza | Archivo | Notas |
| --- | --- | --- |
| Cuerpo de lana | `cuerpo-lana.svg` | Siempre blanco |
| Lana de la cabeza (ovejita) | `cabeza-lana-ovejita.svg` | Va encima de la frente |
| Lana de la cabeza (ovejito) | `cabeza-lana-ovejito.svg` | Con el mechón |
| Cara | `cara.svg` | **En gris neutro** (ver tono de piel) |
| Oreja izquierda y derecha | `oreja-izq.svg`, `oreja-der.svg` | Parte exterior en gris neutro; interior rosado, en una capa aparte |
| Brazo izquierdo y derecho | `brazo-izq.svg`, `brazo-der.svg` | En gris neutro; articulación en el hombro |
| Pierna izquierda y derecha | `pierna-izq.svg`, `pierna-der.svg` | En gris neutro |
| Ojos | `ojos-abiertos.svg`, `ojos-cerrados.svg`, `ojos-felices.svg` (forma de ^ ^), `ojos-tristes.svg` | Con versión de pestañas para la ovejita |
| Cejas | `cejas-normal.svg`, `cejas-tristes.svg`, `cejas-sorpresa.svg` | Para el ovejito; opcionales en la ovejita |
| Bocas | `boca-sonrisa.svg`, `boca-abierta.svg`, `boca-o.svg`, `boca-triste.svg`, `boca-cerrada.svg` | Las cuatro primeras sirven también para hablar |
| Mejillas | `mejillas.svg` | Capa aparte, para mostrar u ocultar |
| Sombra en el piso | `sombra.svg` | |

## Tono de piel

La cara, las orejas (por fuera), los brazos y las piernas se entregan en **escala de grises**: un gris claro de base y un gris un poco más oscuro para la sombra. El juego los colorea con el tono que elija el jugador (7 tonos, del rosado claro al negro) y la sombra se conserva. El contorno marrón y el interior rosado de las orejas no se tiñen.

## Puntos de articulación (para animar)

Marcar en el archivo maestro dónde gira cada pieza: cuello (cabeza), hombros (brazos), caderas (piernas), base de cada oreja.

## Accesorios (segunda etapa)

Cada accesorio es un SVG aparte, dibujado sobre el mismo lienzo, en la posición donde va puesto:

| Espacio | Primeros accesorios |
| --- | --- |
| Cabeza | Gorro de lana, corona de flores, sombrero de pastor |
| Ojos | Anteojos redondos |
| Cuello | Bufanda, moño |
| Cuerpo | Chaleco, túnica |
| Patas | Botas |
| Mano | Biblia pequeña, cayado |

Los gorros tienen que tapar la lana de la cabeza de las dos variantes.
