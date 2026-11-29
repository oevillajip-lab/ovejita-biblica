# Imágenes: raster hoy, vector cuando esté listo

Todas las ilustraciones se muestran con `GameImage` (`app/lib/core/ui/game_image.dart`), que acepta:

- **Raster:** `.png`, `.jpg`, `.webp`.
- **Vector:** `.svg` (con `flutter_svg`).

Los `.eps` no se pueden mostrar en el teléfono: se exportan a `.svg` (Illustrator, Inkscape o Affinity: "Exportar como SVG", texto convertido a trazos, sin imágenes incrustadas).

## Cómo cambiar una imagen por su versión vectorial

| Qué | Dónde se cambia |
| --- | --- |
| Mapas (general, Canaán, zonas) | Ruta `imagen` en `app/assets/mapa/mapa.json` |
| Piezas del personaje | Archivos en `assets/characters/<id>/...` con el mismo nombre en `.svg` y `"format": "svg"` en el `rig` de `character.json` |
| Logo de la portada | `assets/branding/logo.png` → `logo.svg` (y la ruta en `cover_screen.dart`) |
| Íconos de la interfaz | `assets/icons/` |

## Recomendación

- **Personajes, accesorios, íconos y logo:** ideales en SVG (colores planos, pocos trazos, se ven nítidos a cualquier tamaño).
- **Mapas y fondos muy detallados:** como vector pueden pesar mucho y hacer lenta la app. Conviene raster en alta resolución (2000 px de ancho o más, en `.webp`) o un SVG simplificado.
- El ícono de la app (el que aparece en el teléfono) siempre es PNG: lo exigen Android e iOS.

## Tamaños al pasar a SVG

La app no usa píxeles fijos: todo se ubica en proporción. Lo único que importa es que el SVG tenga **las mismas proporciones y el mismo encuadre** que la imagen que reemplaza.

- **Mapas:** los pines se guardan como posición relativa (0 a 1) sobre la imagen. Si el SVG tiene la misma proporción (por ejemplo 941 × 1672, o 1882 × 3344) y el mismo dibujo, los pines quedan en su lugar. `ancho` y `alto` en `mapa.json` solo indican la proporción.
- **Piezas del personaje:** cada pieza se dibuja dentro de su rectángulo del armado (`armado.json`), estirándose a ese tamaño. El SVG debe tener el mismo encuadre que el PNG, sin márgenes extra; lo ideal es `viewBox="0 0 ancho alto"` con los mismos números que el PNG. Después de cambiar piezas, correr `python3 tool/manifiesto_piezas.py`, que lee el tamaño del viewBox de cada SVG.
- **Logo:** se ajusta solo al espacio disponible; solo conviene que no tenga márgenes vacíos.
