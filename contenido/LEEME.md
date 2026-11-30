# Contenido sin compilar

Todo lo que se sube a esta carpeta llega solo al servidor: la tarea **Contenido**
de GitHub lo carga en Supabase y el juego lo descarga sin un APK nuevo.

## Accesorios

Subí la imagen **PNG con fondo transparente**. El nombre del archivo es su
nombre en el juego (`gorro-azul.png` → "Gorro azul"). La carpeta decide si
está libre o bloqueado:

| Carpeta | Qué pasa |
|---|---|
| `accesorios/cabeza/` | Libre: todos lo tienen ya. |
| `accesorios/cabeza/bloqueados/` | Bloqueado: se gana al terminar el mapa, o de sorpresa al completar cualquier zona. |
| `accesorios/cabeza/zona-3/` | Bloqueado: se gana al completar la zona 3 (Abraham). |

Lo mismo para `ojos`, `cuello`, `cuerpo`, `espalda` y `mano`. Las carpetas
`zona-N` se crean al subir (escribí `zona-5/gorro.png` como nombre).
Zonas: 1 Edén, 2 Diluvio, 3 Abraham, 4 Egipto, 5 Sinaí, 6 Desierto,
7 Jericó, 8 David, 9 Belén, 10 Galilea, 11 Pascua.

Para pasar un accesorio de bloqueado a libre (o al revés), movelo de carpeta.
Si borrás la imagen, el accesorio se apaga.

Opcional, en `accesorios.json`: otro nombre, posición o apagar uno de los
que vienen con el juego.

```json
[
  {"id": "gorro-azul", "nombre": "Gorro de invierno", "x": 455, "y": 215, "w": 640},
  {"id": "corona", "activo": false}
]
```

## Historias

Están en `historias.json`. Cada historia tiene `zona`, `titulo`, `fondo` y
`momentos` (cada uno con `texto` y, si habla un personaje, `quien`). Si
borrás una del archivo, deja de aparecer.
