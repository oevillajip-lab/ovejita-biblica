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

## Estado (14/12/2026): hecho

Los dibujos están en `contenido/recursos/assets/iconos/` (talento, espiga,
perla, estrella, estrella-apagada, reloj, corazon, corazon-vacio, pasos, mana,
copa, candado, racha, semilla, check, cruz, destello, femenino, masculino,
intercambiar) y los medallones de los botones del inicio en
`assets/inicio/`. La lámpara sigue siendo `juegos/objetos/lampara.png`.

Decisiones tomadas:
1. Los «puntos» de los juegos y del ranking son la **copa**.
2. Dátiles y pan siguen siendo dibujos aparte.
3. Las marcas ✔ ✖ ✦ ♀ ♂ son los dibujos check, cruz, destello, femenino y
   masculino.

Cómo quedó:
- App: un solo widget, `IconoJuego` (`core/ui/icono_juego.dart`); `EspigaIcon`,
  `TalentoIcon`, `PasosIcon` y `EstrellaIcon` lo usan por dentro. Los dibujos
  viejos de monedas, espigas, estrella, corazón, huella, maná y perla se
  reemplazaron por el mismo dibujo, así nada queda con otra cara.
- Juegos HTML: `juegos-html/base/iconos.json` es el registro (`Ovi.ico('copa')`);
  en los textos, `{e3}` son tres estrellas con el dibujo ({e2} dos, {e1} una).
- Prueba `app/test/sin_iconos_genericos_test.dart`: impide `Icons.favorite`,
  `Icons.star`, `Icons.lock`, etc., emojis y símbolos (★ 🔥 🔒…) en la app y en
  los juegos HTML.
- Para cambiar un dibujo después: se reemplaza el archivo y se publica el
  contenido; los juegos HTML se vuelven a armar con `armar.py` (llevan los
  dibujos incrustados).

## Pedido de dibujos (copiar y pegar)

Adjuntar `estilo-de-referencia.jpg`.

```
Usando EXACTAMENTE el mismo estilo de la imagen adjunta (cartoon tierno, contorno marrón oscuro grueso y parejo, colores planos con sombreado suave), dibuja una hoja de ÍCONOS de un juego de niños, cada uno suelto, centrado, de frente, del mismo tamaño y con el mismo grosor de contorno:
1) moneda dorada de talento con una espiga de trigo en relieve en el centro; 2) espiga de trigo dorada, sola, inclinada; 3) perla blanca brillante; 4) estrella dorada de cinco puntas; 5) la misma estrella, pero gris y apagada; 6) reloj de arena con marco de madera y arena dorada; 7) corazón rojo; 8) el mismo corazón, pero gris y vacío; 9) lámpara de aceite antigua encendida, de barro anaranjado; 10) huellita de oveja (pezuña doble) morada; 11) maná: un pancito redondo blanco con destellos; 12) copa dorada de campeón con dos asas; 13) candado cerrado gris azulado; 14) llama de fuego con ojitos amables, naranja y amarilla; 15) semilla con un brotecito verde de dos hojas.
Reglas: fondo blanco puro y liso, cada ícono separado con mucho espacio, nada se toca ni se superpone, sin sombras en el piso, sin textos ni números. Imagen cuadrada, alta resolución.
```

## Botones de juego y ruleta (14/12/2026)
- `iconos/boton-izq|der|arriba|abajo|a|b.png`: la cruceta de todos los juegos HTML
  (`base/cruceta.js` los toma de `R.img`; sin dibujo, cae al botón de colores).
- `iconos/joy-base.png` y `joy-palanca.png`: el joystick de «Junta tu rebaño».
- `iconos/boton-jugar.png`: el «¡A jugar!» y `boton-izq|der` las flechas de nivel.
- `iconos/ruleta-antiguo|nuevo|personajes|milagros|libros.png`: las cinco
  categorías de la ruleta (`RouletteCategory.icono`).
- En los consejos de los juegos, `{izq}` y `{der}` se vuelven las flechas.
- La aventura (`viajera`) lleva estos botones dentro del propio HTML.
