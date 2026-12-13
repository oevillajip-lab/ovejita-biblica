# Estructura del código: dónde está cada cosa

La regla: **cada juego y cada pantalla en su propia carpeta, y cada archivo
con una sola función**. Tocar un juego no toca a los demás.

## App (`app/lib/`)

| Carpeta | Qué hay |
|---|---|
| `games/<juego>/` | Un juego de la app entero: `rebano/`, `atrapar/`, `carrera/`, `trivia/`... Nada de un juego vive fuera de su carpeta. Los que están en HTML (memoria, honda, bloques, laberinto, rompecabezas…) no tienen copia acá. |
| `games/catalogo.dart` | El catálogo único: el ÚNICO lugar donde se crea un juego. Lista, desafíos y aventura abren los juegos por su id; si el servidor lo tiene en HTML, se abre ese. `test/catalogo_test.dart` falla si un juego se crea en otro lado. |
| `games/comun/` | Lo que comparten los juegos: marcador, corazones, botones, cielo (`game_kit.dart`, `game_common.dart`), muñecos (`rig_puppet.dart`, `side_sheep.dart`) y el marco de minijuego. |
| `features/<pantalla>/` | Cada pantalla: `home/` (inicio), `album/`, `players/` (jugadores), `rebano/`, `desafio/`, `roulette/`, `adventure/` (mapa), `stop_games/` (paradas)... |
| `core/` | Lo general: `app_state/` (estado de la cuenta), `errores/`, `sound/`, `ui/` (piezas de interfaz y `diseno.dart`), `theme/`, `offline/`, `resources/` (descargas del contenido). |

### Archivos grandes partidos por función

Cuando un juego o pantalla crece, se parte en una carpeta propia con
`partes/` (lógica) y `widgets/` (piezas de dibujo). Ejemplo, la honda:

```
games/rebano/
  rebano_game.dart       el juego: datos, inicio y pantalla principal
  partes/partida.dart    armar niveles, empezar, terminar
  partes/movimiento.dart cada cuadro: ovejas, perro y corral
  partes/piezas.dart     ovejas, obstáculos y premios
```

Lo mismo en `features/home/`, `core/app_state/` (conexión, billetera,
juegos, lecturas, sesión), `features/album/`, `features/players/`,
`features/rebano/`, `features/stop_games/`, `games/rebano/`,
`games/viajera/`, `games/trivia/`, `features/roulette/`, `features/adventure/`.

Técnicamente son `part` de la misma biblioteca: los métodos de `partes/`
son extensiones del mismo estado, así que se ven entre sí sin volverse
públicos. Dentro de una parte, `setState` se llama `_redibujar` y
`notifyListeners` se llama `_avisar` (Flutter solo deja llamarlos desde la
propia clase).

Tope recomendado: **unas 500 líneas por archivo**. Si pasa, se parte.

## Errores

Nunca `catch (_)` callado. Todo `catch` anota el error:

```dart
} catch (fallo, pila) {
  Errores.anotar(fallo, pila, 'rebano.cargar');
  // lo que hace la pantalla cuando falla
}
```

Los de "sin conexión" se descartan solos (son normales). El resto llega a
la tabla `errores_app` y por correo una vez por día (tarea "Errores de la app").

## Servidor (`supabase/`)

| Carpeta | Qué hay |
|---|---|
| `migrations/` | Cambios de la base, en orden. Se aplican solos al subir a main. |
| `pruebas/` | Pruebas del servidor (`prueba_*.sql`). Corren en cada subida y antes de producción. |
| `aplicar_migracion.sh` | Aplica una migración con la guardia de datos. |
| `functions/` | Funciones (avisos al teléfono, alertas, etc.). |

### Que no se pierdan datos

1. Toda migración corre primero en una base vacía con todas las pruebas.
2. En producción pasa por la **guardia de datos**: si alguna tabla pierde
   filas, se deshace entera. Si de verdad tiene que borrar, la migración lo
   dice en una línea: `-- permite-borrar: tabla1, tabla2`.
3. Copia de seguridad diaria (tarea "Copia de seguridad", 30 días).

Para probar una regla nueva del servidor: agregar `supabase/pruebas/prueba_<tema>.sql`
con `pg_temp.debe(condición, 'qué debería pasar')` (ver las que ya están).
