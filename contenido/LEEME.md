# Contenido sin compilar

Todo lo que se sube a esta carpeta llega solo al servidor: la tarea **Contenido**
de GitHub lo carga en Supabase y el juego lo descarga sin un APK nuevo.

## Accesorios

Todos los accesorios viven acá; el juego no trae ninguno adentro. Al abrir el
juego descarga la lista y **todas las imágenes en segundo plano**, sin entrar
al Armario. Los libres se pueden usar ya; los bloqueados se ven como silueta
con candado hasta ganarlos.

Subí la imagen **PNG con fondo transparente**. El nombre del archivo es su
nombre en el juego (`gorro-azul.png` → "Gorro azul"). La carpeta decide si
está libre o bloqueado:

| Carpeta | Qué pasa |
|---|---|
| `accesorios/cabeza/` | Libre: todos lo tienen ya. |
| `accesorios/cabeza/bloqueados/zona-3/` | Se gana al completar la zona 3 (Abraham). |
| `accesorios/cabeza/bloqueados/` | Se gana al terminar el mapa (la última zona). |

Lo mismo para `ojos`, `cuello`, `cuerpo`, `espalda` y `mano`. Las carpetas
`zona-N` se crean al subir (escribí `bloqueados/zona-5/gorro.png` como nombre).
Zonas: 1 Edén, 2 Diluvio, 3 Abraham, 4 Egipto, 5 Sinaí, 6 Desierto,
7 Jericó, 8 Jueces y Rut, 9 David, 10 Elías y Eliseo, 11 Profetas,
12 Belén, 13 Galilea, 14 Pascua, 15 Iglesia primitiva, 16 Pablo,
17 Cartas y Apocalipsis.

Para pasar un accesorio de bloqueado a libre (o al revés), movelo de carpeta.
Si borrás la imagen, el accesorio desaparece del juego y de todas las listas.

`accesorios.json` **se ordena solo**: cada imagen nueva entra con su nombre y
posición, y cada imagen borrada sale. No hace falta tocarlo para agregar ni
para borrar. Editalo solo para cambiar el nombre, la posición sobre la ovejita
o apagar un accesorio sin borrarlo:

```json
 {"id": "gorro-azul", "nombre": "Gorro de invierno", "x": 455, "y": 215, "w": 640},
 {"id": "corona", "nombre": "Corona", "x": 455, "y": 190, "w": 560, "activo": false}
```

## Recursos (personajes, ovejitas, escenas, mapas y juegos)

Todas las imágenes del juego (menos íconos, monedas y logo) viven en
`recursos/`, con la misma ruta que usa el juego:

| Carpeta | Qué hay |
|---|---|
| `recursos/assets/characters/` | Ovejita y carnerito en piezas, caras, bocas y símbolos, con sus archivos de armado (`character.json`, `armado.json`, `partes.json`). |
| `recursos/assets/personajes/` | Personajes bíblicos. |
| `recursos/assets/escenas/` | Fondos de historias. |
| `recursos/assets/mapa/` | Mapa general, Canaán, las zonas y `mapa.json` (paradas). |
| `recursos/assets/juegos/` | Dibujos y fondos de los juegos (y sus `rig.json`). |

**Para cambiar una imagen:** subí la nueva con el mismo nombre y en la misma
carpeta. **Para agregar:** subila donde corresponda. **Para quitar:** borrala.
La tarea Contenido la publica, actualiza la lista del servidor y borra lo que
ya no está; cada teléfono baja solo lo nuevo y borra lo viejo. No hace falta
compilar.

Si una pieza nueva cambia de tamaño o de lugar (por ejemplo las piezas de la
ovejita), actualizá también su archivo de armado en la misma carpeta.

Al instalar, el juego descarga todo en segundo plano (con una barrita en el
inicio). Los mapas de cada zona se bajan cuando se desbloquea esa zona.

## Historias

Están en `historias.json`. Cada historia tiene `zona`, `titulo`, `fondo` y
`momentos` (cada uno con `texto` y, si habla un personaje, `quien`). Si
borrás una del archivo, deja de aparecer.
