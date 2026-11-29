# Guía de estilo

Estilo general: **claro, limpio y minimalista**, con detalles dorados finos. Alegre en el perfil de niños, sobrio y elegante en el de adultos.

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
