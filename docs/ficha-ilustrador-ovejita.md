# Ficha para el ilustrador: ovejita y ovejito

Referencia aprobada: [`app/assets/characters/ovejita/referencia/propuesta-ovejita-y-ovejito-v1.jpg`](../app/assets/characters/ovejita/referencia/propuesta-ovejita-y-ovejito-v1.jpg)

Dos variantes que el jugador elige al crear su personaje:

- **Ovejita:** ojos con pestañas, mejillas rosadas, lana redondeada en la cabeza.
- **Ovejito:** ojos **sin** pestañas, cejas, mechón de lana despeinado arriba, **sin** mejillas rosadas.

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
| Cara | `cara.svg` | Color piel de la referencia |
| Oreja izquierda y derecha | `oreja-izq.svg`, `oreja-der.svg` | Interior rosado |
| Brazo izquierdo y derecho | `brazo-izq.svg`, `brazo-der.svg` | Articulación en el hombro |
| Pierna izquierda y derecha | `pierna-izq.svg`, `pierna-der.svg` | |
| Ojos | `ojos-abiertos.svg`, `ojos-cerrados.svg`, `ojos-felices.svg` (forma de ^ ^), `ojos-tristes.svg` | Dos juegos: con pestañas (ovejita) y sin pestañas (ovejito) |
| Cejas | `cejas-normal.svg`, `cejas-tristes.svg`, `cejas-sorpresa.svg` | Para el ovejito; opcionales en la ovejita |
| Bocas | `boca-sonrisa.svg`, `boca-abierta.svg`, `boca-o.svg`, `boca-triste.svg`, `boca-cerrada.svg` | Las cuatro primeras sirven también para hablar |
| Mejillas | `mejillas.svg` | Solo la ovejita |
| Sombra en el piso | `sombra.svg` | |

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
