# Guía de estilo

La app tiene **dos estilos** y cambia sola según el rango de edad del perfil:

| Estilo | Rangos de edad | Cómo se ve |
| --- | --- | --- |
| **Colorido** | 3 a 6 y 7 a 11 años | Escena animada de fondo (cielo, sol o luna, nubes, pajaritos, mariposas, pasto), botones gruesos de colores con contorno oscuro, títulos con letras de colores, Fredoka |
| **Minimalista** | 12 a 17 y adultos | Fondo blanco, detalles dorados finos, tarjetas sobrias, Roboto |

Lo que sigue en esta guía (colores claros, dorado, íconos de línea) es el estilo **minimalista**. El colorido está al final.

Los valores exactos están en [`design/tokens.json`](../design/tokens.json) y en código en `app/lib/core/theme/`. Si se cambia un color o una tipografía, se cambia en esos dos lugares y en ningún otro.

## Colores

| Uso | Nombre | Valor |
| --- | --- | --- |
| Fondo principal | `background` | `#FFFFFF` |
| Superficie (tarjetas) | `surface` | `#FAF8F3` (blanco cálido) |
| Línea dorada de íconos y bordes | `gold` | `#C9A54C` |
| Dorado suave (fondos de detalle) | `goldSoft` | `#F3E9CF` |
| Texto principal | `textPrimary` | `#2B2B2B` |
| Texto secundario | `textSecondary` | `#6B6B6B` |
| Éxito (respuesta correcta) | `success` | `#5BAE7A` |
| Error suave (respuesta incorrecta) | `error` | `#E07A6B` |

Reglas:

- El fondo es siempre blanco o blanco cálido. Nada de fondos oscuros ni saturados.
- El dorado se usa en líneas finas y detalles, nunca como relleno grande.
- El perfil de niños puede sumar colores pastel en las ilustraciones, pero la interfaz (botones, menús) sigue esta paleta.

## Tipografía

| Perfil | Fuente | Uso |
| --- | --- | --- |
| Jóvenes y adultos | **Roboto** | Toda la interfaz |
| Niños (3 a 11 años) | **Fredoka** | Toda la interfaz: redondeada y alegre, fácil de leer |

- **Nunca Comic Sans.**
- Las dos fuentes son de Google Fonts, con licencia libre (SIL Open Font License). Los archivos están en `app/assets/fonts/`.
- El tema cambia de fuente automáticamente según el rango de edad del perfil.

## Íconos

- Estilo de **línea fina dorada** (`gold`), trazo de 1,5 px a 24 px de tamaño, sin relleno o con relleno mínimo.
- Formato **SVG**, un ícono por archivo, en `app/assets/icons/`.
- Nombre en minúsculas con guiones: `icono-pasos.svg`, `icono-pasaporte.svg`, `icono-mapa.svg`.
- Esquinas redondeadas y formas simples. Nada de sombras ni degradados.

## Personajes

- Estilo cartoon tierno, contornos suaves, colores planos.
- Cada personaje tiene su carpeta en `app/assets/characters/<nombre>/` con su ficha (`character.json`) y su hoja de referencia (frente, perfil, colores, expresiones).
- La lana es siempre blanca y la piel tiene un solo color (el de la referencia). No hay elección de tono de piel.
- La ovejita lleva pestañas y mejillas rosadas; el ovejito lleva cejas, sin pestañas ni mejillas.

## Botones y tarjetas

- Bordes redondeados de 16 px.
- Botón principal: fondo blanco, borde dorado de 1,5 px, texto oscuro. Al tocarlo, el fondo pasa a `goldSoft`.
- En el perfil de niños los botones son más grandes (mínimo 64 px de alto) y llevan ícono además del texto.

## Estilo colorido (niños)

- **Fondo:** escena animada en `app/lib/core/ui/app_background.dart`. De día (6:00 a 18:59, hora del teléfono): cielo celeste, sol con cara, nubes que pasan, pajaritos y mariposas. De noche: cielo azul oscuro, luna, estrellas que titilan y luciérnagas.
- **Botones** (`AppButton`): de color, contorno oscuro de 3 px, esquinas de 24 px, sombra sólida abajo que se "hunde" al tocar, texto blanco con contorno.
- **Tarjetas de juegos** (`GameCard`): grandes, de color, con el personaje en la expresión del juego.
- **Botones redondos** (`RoundIconButton`): atrás en naranja, inicio en verde, ajustes en azul.
- **Títulos** (`PlayfulTitle`): cada letra de un color con contorno oscuro.
- **Colores:** amarillo `#FFC93C`, naranja `#FF9F43`, azul `#4DB6EA`, rojo `#F2645A`, verde `#6BCB4B`, violeta `#A87BF0`, contorno `#2E2A28`.

Las pantallas usan siempre estos componentes: se dibujan coloridos o minimalistas solos según el perfil, así que no hay que programar cada pantalla dos veces.


## Reglas que el código hace cumplir (`app/lib/core/ui/diseno.dart`)

- **Una sola línea**: los textos usan `TextoUnaLinea`; si no entran se
  achican, nunca pasan a dos renglones ni se encimen.
- **Mismo tamaño entre hermanos**: las frases de una fila de botones van
  dentro de `TamanoComun`, con el tamaño que le sirve a la más larga
  (`Diseno.tamanoParaTodos`). Ejemplo: Aventura, ¡A girar! y Trivia.
- **Contraste**: letra clara sobre fondo oscuro y oscura sobre claro
  (`Diseno.textoSobre(fondo)`).
- **Íconos**: solo los dibujos del juego (contenido / `GameImage`), nunca
  emojis ni íconos genéricos en lugares nuevos.
