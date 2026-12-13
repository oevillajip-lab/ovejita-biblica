# Juegos web (sin compilar)

Un juego web es una página HTML que la app abre dentro de un minijuego. Tiene
lo mismo que los demás: tarjeta en la lista, niveles, puntaje, ranking,
premios (validados en el servidor) y se juega sin conexión una vez bajado.

## Sumar un juego

1. **Archivos:** `contenido/recursos/assets/juegos_web/<id>/index.html` (y lo
   que use: imágenes, sonidos, otros .js). Se publican con el workflow
   Contenido. No van en el APK: se bajan al abrir el juego la primera vez y
   después quedan guardados (se actualizan solos si cambian).
2. **Fila en `games`** (id = `<id>`): `enabled`, `sort_order`, `age_groups` y
   `config.web`:
   - `nombre`, `descripcion`, `portada` (dibujo de la tarjeta, en
     assets/juegos o ruta assets/...).
   - `horizontal`: true → se juega acostado, a pantalla completa.
   - `usa`: dibujos de la app que el juego necesita; se copian en
     `app/<ruta>`. No se escribe a mano: `armar.py --carpeta` deja
     `juegos_web/<id>/usa.json` con todos los que usa el juego y Contenido lo
     copia acá en cada publicación (si un archivo no existe, frena).
   - Lo demás que se ponga en `config.web` le llega al juego en `ajustes`.
3. **`solo_probadores`** (columna de `games`): true → solo lo ven las cuentas
   de `app_config.testers`. Para lanzarlo a todos, ponerla en false.
4. **`config.nuevo_hasta`** (AAAA-MM-DD): la tarjeta lleva «¡Nuevo!» hasta esa
   fecha.
5. **Puntos:** `app_config.puntaje.<id>` → `puntos` (cuánto vale cada cosa) y
   `tope_min` (máximo por minuto). El servidor recalcula con esto.
6. **Candado:** como todo juego, si no está en `desbloqueos.iniciales` se
   desbloquea con talentos.
7. **Aviso:** una notificación con datos `{"ir": "juego:<id>"}` lleva directo
   al juego.

## Apagar, ordenar o quitar

- **Ocultar** (cualquier juego, de la app o web): `games.enabled = false`.
- **Ordenar:** `games.sort_order` (menor primero).
- **Pasar un juego de la app a HTML:** poner `config.web` en su misma fila
  (mismo id, ej. `honda`) y subir sus archivos a `juegos_web/honda/`. La
  versión web reemplaza a la de la app y el jugador sigue con su nivel,
  récord y ranking. (Desde la 208.)
- **Juegos de una fecha:** `config.visible_desde` y `config.visible_hasta`
  (AAAA-MM-DD) en la fila: se ve solo esos días (Navidad, Semana Santa…).
  Sirve para cualquier juego. (Desde la 208.)
- **Quitar un juego web del todo:** borrar su carpeta de `contenido/` y
  publicar Contenido. Cada teléfono borra sus archivos (y la copia armada
  para abrirlo) la próxima vez que se conecta: no queda ocupando lugar.
- El juego se abre adentro de la app, desde los archivos del teléfono: no
  abre el navegador ni deja ir a páginas de afuera. Los acostados ocupan toda
  la pantalla y llevan una X arriba a la derecha para salir.

## Controles

Los juegos con botones usan `juegos-html/base/cruceta.js`: botones cartoon y
medio transparentes, ◀ ▶ a la izquierda y B y A a la derecha; cada juego dice
qué hace cada uno y el que no usa no se ve. La gran aventura: A salta (otra
vez en el aire, doble salto) y B corre; sus valores están en `juegos.json` →
`aventura.fisica` (`correr`, `saltos_en_el_aire`, `doble_salto`). La pesca: ◀ ▶
mueven la barca y A baja el anzuelo (al soltarlo sube; un pez por vez). El arca se juega tocando la pantalla.

## Cómo habla el juego con la app

La app llama `window.oviIniciar(datos)` cuando la página cargó (y otra vez si
el juego manda `listo`). `datos`:

| campo | qué es |
|---|---|
| `edad` | 0: 3-6 años · 1: 7-11 · 2: jóvenes · 3: adultos |
| `nivel` | nivel del jugador en este juego |
| `personaje` | `ovejita` u `ovejito` |
| `noche` | true de 19 a 6 h |
| `puntos` | lo que vale cada cosa (de app_config.puntaje) |
| `ajustes` | `games.config.web` |
| `mejoras` | mejoras compradas en la tienda (`{"piedra": 2}`) |
| `lampara` | true si el servidor escondió una lamparita en esta partida |
| `modo` | `libre` (minijuego), `desafio` o `parada` (aventura) |
| `semilla` | desafío: número para `Ovi.azar()`; los dos jugadores reciben la misma |
| `desafio` | desafío: ajustes del juego (app_config `desafios.minijuegos`) |
| `parada` | parada: lo que pide la prueba (juegos.json → `paradas.pruebas`): parejas, segundos, `cartas`, `imagen`, `recorte`, `lado`, `facil`, `final`… |

### Modos: un mismo juego para la lista, los desafíos y la aventura

Todos los lugares abren los juegos por su id con el catálogo de la app
(`lib/games/catalogo.dart`): si el juego está acá en HTML, se abre el HTML
en la lista de minijuegos, en los desafíos y en las paradas. Por eso cada
juego HTML entiende los tres modos (`Ovi.modo()`):

- **libre**: lo de siempre, con niveles, resumen de estrellas y premios.
- **desafio**: arma la partida con `Ovi.azar()` (con la semilla, la misma
  para los dos) y los números de `Ovi.desafio`; no muestra resumen y termina
  con `Ovi.fin({..., marca: {ms, puntos, extra, completo, datos}})`, la marca
  que compara el servidor (`desafio_mini_terminar`).
- **parada**: usa lo que manda `Ovi.parada` (por ejemplo las cartas de la
  parada); no muestra resumen y termina con sus estrellas.

Los dibujos de la app que pide una parada llegan en la carpeta del juego,
bajo `app/`: `Ovi.ruta(clave)` da la dirección de cualquiera.

### Los juegos de la aventura (todos en HTML)

Solo la trivia, ¡A girar! y la aventura siguen en la app. Todo lo demás es
HTML y se arma con `python3 juegos-html/armar.py <id> --carpeta <id>`:

| id | juego | `Ovi.parada` trae |
|---|---|---|
| `toca` | Toca a los zorros | — |
| `elegir` | Elegir (arca, etc.) | `pedido`, `correctos`, `otros`, `destino`, `segundos` |
| `oveja` | La oveja perdida (el gusanito) | — |
| `atrapar` | Atrapar | `pedido`, `buenos`, `malos`, `fondo`, `fondo_imagen`, `meta`, `segundos` |
| `escena` | Arma la escena | `titulo`, `fondo`, `lugares`, `nombres` |
| `ordenar` | Ordena los hechos | `eventos`, `segundos` |
| `rebano` | Junta tu rebaño | — |
| `figura` | Arma la figura | — |
| `encuentra` | ¿Dónde está la ovejita? | — |
| `viajera` | La gran aventura | `nivel` (el mundo), `largo_factor` |

La carrera vertical ya no existe: las paradas de «carrera» abren `viajera`
(la aventura horizontal) en el mundo de la zona, con el tramo más corto
(`juegos.json → paradas.largo_viajera`).

**Ajustes** (sin compilar): los números de cada juego (metas, segundos,
velocidades, por edad) se cambian en `games.config.web.<id>`; el juego los
lee de `Ovi.datos.ajustes.<id>` y, si faltan, usa los de siempre. Por ejemplo
`games.config.web.rebano = {"velocidad": [0.34, 0.38, 0.42, 0.44]}`.
Las listas de dibujos (escondites, animales, personajes…) están en
juegos.json (`encuentra`, `figura`, `rebano`, `escenas_para_armar`).
`games.config.web.juntables_en_parada = true` hace que las espigas y los
talentos que junta el jugador se cobren al terminar la parada.
Los que solo se juegan en la aventura tienen la fila apagada
(`enabled = false`): no salen en la lista de minijuegos.

Qué juegos se pueden desafiar está en app_config `desafios.juegos` (nombre,
reglas y cómo se muestra la marca). Las pruebas de las paradas y su orden,
en juegos.json → `paradas`.

El juego le manda mensajes con `OviApp.postMessage(JSON.stringify({...}))`:

| tipo | campos | qué hace |
|---|---|---|
| `listo` | — | pide los datos de nuevo |
| `sumar` | `que`, `n` | suma al puntaje (`que` es una clave de `puntos`) |
| `sonido` | `nombre` | toca un sonido de la app (assets/sonidos/sonidos.json) |
| `vibrar` | `fuerza`: suave, golpe, fuerte | vibra |
| `fin` | `gano`, `estrellas` (0-3), `espigas`, `talentos`, `datos`, `nivel`, `lamparas`, `marca` (desafío) | termina la partida: `nivel` = hasta qué nivel llegó (si no viene, uno más si ganó); `lamparas` = 1 si atrapó la lamparita escondida |
| `error` | `mensaje` | queda anotado en los errores de la app |

Con `config.web.tienda: "piedra"` la entrada muestra la tienda de la piedra (como la honda); el juego recibe lo comprado en `mejoras`.

Si `OviApp` no existe (abierto en un navegador), el juego tiene que arrancar
solo con valores de prueba: así se prueba desde el navegador antes de subirlo.

Ejemplo completo: `contenido/recursos/assets/juegos_web/pesca_milagrosa/`.
