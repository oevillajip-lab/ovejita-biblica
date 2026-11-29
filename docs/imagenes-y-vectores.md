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
