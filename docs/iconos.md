# Íconos del juego: auditoría y plan para unificarlos

Regla: cada cosa del juego (moneda, espiga, estrella, reloj…) tiene UN solo
dibujo, el mismo en la app y en todos los juegos HTML. Nunca íconos de Android
(`Icons.*`), emojis ni símbolos de texto (★ ♥ ⌛ 🔥) en lugar del dibujo.

## Qué hay hoy (auditoría del 14/12/2026)

| Cosa | Dibujos distintos | Pintado en código | Ícono de Android | Símbolo de texto |
|---|---|---|---|---|
| Talento (moneda) | `mundo/talento.png`, `premios/moneda.png`, `premios/monedas.png` | `TalentoIcon` (12 usos en la app) | – | – |
| Espiga | `honda/premio-espiga.png`, `mundo/lab-espiga.png`, `premios/espigas.png` | `EspigaIcon` (9 usos) | `Icons.spa_rounded` (1) | – |
| Estrella | `iconos/estrella.png`, `premios/estrella.png`, `objetos/estrella-belen.png` (puntos en los juegos HTML) | – | `Icons.star_rounded` / `star_outline` (4) | ★ ☆ ✦ (147 en los juegos HTML, 20 en la app) |
| Reloj | `iconos/reloj.png` (reloj de arena) | – | `Icons.timer_rounded` / `schedule_rounded` (3, barra de arriba de los juegos) | – |
| Corazón (vida) | `honda/premio-corazon.png`, `premios/corazon.png`, `characters/comun/simbolos/corazon.png` | – | `Icons.favorite*` (8, vidas de los juegos) | – |
| Lámpara | `objetos/lampara.png` (la misma en todos lados) | – | – | – |
| Pasos | `premios/huella.png`, `app/assets/icons/icono-pasos.svg` | `PasosIcon` = `Icons.pets` (6 usos) | `Icons.pets` | 🐾 (1) |
| Perla | `perlas/perla.png` | – | – | – |
| Maná / pan / dátiles | `premios/mana.png`, `comida/mana.png`, `comida/datiles.png`, `mundo/datiles.png`, `comida/pan.png` | – | `Icons.restaurant_rounded` (1) | – |
| Copa (puntos, ranking) | no hay dibujo | – | `Icons.emoji_events_rounded` (11), `workspace_premium` | – |
| Candado | no hay dibujo | – | `Icons.lock*` (11) | 🔒 (1) |
| Racha (fuego) | no hay dibujo | – | `Icons.local_fire_department_rounded` (1) | 🔥 (3) |
| Semilla | `iconos/semilla.png` | – | `Icons.spa_rounded` (1) | 🌱 (2) |

Marcas dibujadas con letras en los juegos HTML: ✔ (Elegir), ✖ (Encuentra),
✦ (Memoria), ♀ ♂ (Arca), 🐾 y ↔ (intro de la aventura). Las flechas ◀ ▶ y la ✕
son botones cartoon del juego (no cuentan).

## Los íconos únicos (a crear, uno por cosa)

Van en `contenido/recursos/assets/iconos/<id>.png` (PNG transparente de
512 × 512, sin texto). Cambiar un archivo cambia el dibujo en toda la app y los
juegos sin compilar.

| id | Qué es |
|---|---|
| `talento` | Moneda de talentos |
| `espiga` | Espiga de trigo (comida) |
| `perla` | Perla |
| `estrella` | Estrella llena (puntaje y estrellas) |
| `estrella-apagada` | La misma estrella, vacía |
| `reloj` | Tiempo |
| `corazon` | Vida |
| `corazon-vacio` | El mismo corazón, perdido |
| `lampara` | Energía (ya existe, se pasa a esta carpeta) |
| `pasos` | Pasos (huellita) |
| `mana` | Maná / comida del cielo |
| `copa` | Puntos y ranking |
| `candado` | Bloqueado |
| `racha` | Racha de días (fuego) |
| `semilla` | Semilla (ya existe) |

## Decisiones pendientes (del dueño del juego)

1. «Puntos» en los juegos HTML hoy usa el destello de Belén. ¿Pasa a ser la
   estrella, la copa o la moneda?
2. ¿Los dátiles y el pan siguen siendo dibujos aparte de la espiga y el maná?
3. ¿Las marcas ✔ ✖ ✦ ♀ ♂ se dibujan en el estilo del juego o se reemplazan por
   dibujos nuevos?

## Cómo se aplica (después de tener los dibujos)

1. Un solo registro `assets/iconos/iconos.json` (id → archivo) que leen la app y
   la base de los juegos HTML (`base/iconos.json`).
2. En la app: un único widget `IconoJuego('id')`; `EspigaIcon`, `TalentoIcon`,
   `PasosIcon`, `EstrellaIcon` y los `Icons.*` de la lista se reemplazan por él.
3. En los juegos HTML: `Ovi.ico('id')`; las estrellas de los textos (★★★) pasan
   a ser el dibujo de la estrella.
4. Prueba que impide `Icons.` de economía, emojis y ★ ♥ en el código.
5. La app se compila una vez (cambia código); los dibujos nuevos después se
   publican solo por el servidor.

## Pedido de dibujos (copiar y pegar)

Adjuntar `estilo-de-referencia.jpg`.

```
Usando EXACTAMENTE el mismo estilo de la imagen adjunta (cartoon tierno, contorno marrón oscuro grueso y parejo, colores planos con sombreado suave), dibuja una hoja de ÍCONOS de un juego de niños, cada uno suelto, centrado, de frente, del mismo tamaño y con el mismo grosor de contorno:
1) moneda dorada de talento con una espiga de trigo en relieve en el centro; 2) espiga de trigo dorada, sola, inclinada; 3) perla blanca brillante; 4) estrella dorada de cinco puntas; 5) la misma estrella, pero gris y apagada; 6) reloj de arena con marco de madera y arena dorada; 7) corazón rojo; 8) el mismo corazón, pero gris y vacío; 9) lámpara de aceite antigua encendida, de barro anaranjado; 10) huellita de oveja (pezuña doble) morada; 11) maná: un pancito redondo blanco con destellos; 12) copa dorada de campeón con dos asas; 13) candado cerrado gris azulado; 14) llama de fuego con ojitos amables, naranja y amarilla; 15) semilla con un brotecito verde de dos hojas.
Reglas: fondo blanco puro y liso, cada ícono separado con mucho espacio, nada se toca ni se superpone, sin sombras en el piso, sin textos ni números. Imagen cuadrada, alta resolución.
```
