# Manejar el juego desde el servidor (sin compilar)

Todo se hace en el panel de Supabase: **Table Editor** para las tablas y
**SQL Editor** para los comandos. Las notificaciones al teléfono salen solas
(tarea "Notificaciones", cada 10 minutos).

## Juegos (tabla `games`)

| Columna | Qué hace |
|---|---|
| `enabled` | `false` = no aparece en la lista. |
| `estado` | `disponible` · `proximamente` (se ve apagado, "Próximamente") · `no_disponible` (apagado, con `aviso`). |
| `aviso` | Frase corta debajo del juego (por ejemplo "En mantenimiento"). |
| `nombre`, `portada` | Para un juego que todavía no está en la app: aparece como "Próximamente" con ese nombre y esa portada (ruta del contenido). |
| `age_groups`, `sort_order` | Edades y orden. |

## Eventos (tabla `eventos`)

- **Premio extra:** `tipo = multiplicador`, `juego` (trivia, girar, aventura,
  honda, rebano… o `todos`), `multiplicador` (2, 3…), `desde`, `hasta`,
  `titulo`, `mensaje`. En el juego aparece el ×3 y el servidor multiplica.
- **Maratón:** `tipo = maraton`, mismo `juego`/`desde`/`hasta`, y `premios`:
  `[{"puesto":1,"talentos":30,"lamparas":3},{"puesto":2,"talentos":20}]`.
  Al terminar, los premios se entregan solos.
- `edades`: vacío = todos; por ejemplo `{kids_3_6,kids_7_11}` = solo niños.
- `notificar = true`: avisa al teléfono cuando empieza.

```sql
insert into eventos (tipo, juego, multiplicador, titulo, mensaje, desde, hasta)
values ('multiplicador', 'trivia', 3, '¡Trivia ×3 hoy!', 'Juega Trivia y gana el triple',
        now(), now() + interval '1 day');
```

## Avisos en el inicio (tabla `anuncios`)

Tarjeta con `titulo`, `texto`, `imagen` (opcional), `desde`/`hasta`,
`edades`. Con `notificar = true` también llega al teléfono.

- `guia`: nombre de una guía por pasos de `guias.json` (sección `guias`,
  por ejemplo `novedades`). La tarjeta tiene el botón «Ver guía».
- `abrir = true`: la guía sale sola al entrar al juego, una vez por jugador.

```sql
insert into anuncios (titulo, texto, guia, abrir, hasta)
values ('¡Novedades!', 'Mira lo nuevo de Ovi', 'novedades', true, now() + interval '7 days');
```

## Guías y ayudas (contenido: `guias/guias.json`)

- `guia_completa`: la de Ajustes → Ver guía completa.
- `guias`: guías por pasos con nombre, para abrir desde un aviso.
- `ayudas`: la ventanita de primera vez de cada lugar y cada juego (una
  página o varias con `pasos`). Subir `version` la vuelve a mostrar.

## Mensajes a quien quieras (SQL Editor)

Quedan en la campanita y llegan al teléfono:

```sql
select avisar('todos',   '¡Novedad!', 'Hay juego nuevo');
select avisar('ninos',   'Hola chicos', '...');
select avisar('mayores', 'Hola', '...');
select avisar('usuario', 'Hola', 'Solo para vos', '#ABC123');   -- código del jugador
select avisar('rebano',  'Rebaño', 'Junten perlas', 'La Pieba'); -- nombre o código
-- Programado: quinto valor = cuándo
select avisar('todos', 'Mañana maratón', '...', null, '2026-12-05 09:00-03');
```

## Textos de "no se puede" (tabla `mensajes_servidor`)

`motivo` → `texto`. La app muestra ese texto cuando el servidor dice que no
(por ejemplo `nombre_usado`, `juego_no_disponible`). Para un bloqueo nuevo,
se agrega su fila.

## Cumpleaños

- Configuración en `app_config`, clave `cumple`:
  `{"talentos":10,"espigas":5,"lamparas":2,"hora_aviso":9}`.
- El saludo y los versículos están en el contenido:
  `contenido/recursos/assets/cumple/cumple.json`.
- Solo le llega al que cumple, una vez por año.

## Economía (app_config `economia`)

Todos los números de premios, topes y recargas, sin compilar:

- `lamparas`: máximo que se recarga solo y minutos de recarga (la app los
  lee de aquí; un jugador nuevo arranca con el máximo).
- `niveles.base`: el nivel L empieza en base × L × (L − 1) Pasos (100 por
  defecto; con 50 se sube el doble de rápido).
- `trivia`: pasos por acierto, racha, espigas por día, respuestas por partida.
- `paradas`: premios de cada parada y de la final de zona, repeticiones por
  día y segundos mínimos para cerrar una parada.
- `minijuegos`: partidas con pasos por día y pasos por estrella (los topes de
  espigas y talentos siguen en `minigames.caps`).
- `lectura`: palabras por segundo y mínimo/máximo de segundos por capítulo
  (el largo sale de la tabla `biblia_capitulos`).
- `edad`: horas para cambiar de edad sin PIN y días entre cambios.
- `desafios`: cuánto tiene que jugar el que abandona para que el otro gane la
  perla, y la tolerancia del tiempo de los minijuegos.

```sql
update app_config set value = jsonb_set(value, '{lamparas,recarga_min}', '20') where key = 'economia';
```

Reglas fijas: sin conexión no hay Lámparas, ni maratón, ni multiplicador, y
los topes del día son los del día en que llega la partida. El multiplicador
(×N) vale en minijuegos, trivia, ruleta y paradas del mapa.

### Todo lo demás de la economía

| Qué | Dónde |
|---|---|
| Talentos, espigas y lámparas de minijuegos (por partida y por día) | app_config `minigames.caps` |
| Precios de las piedras de la honda | app_config `minigames.shop` |
| Lámparas por leer: cuántas por día, segundos por capítulo, lámparas por lectura | app_config `lamparas` (`lectura_por_dia`, `segundos_capitulo`, `por_lectura`, `tope`) |
| Lo que cuesta abrir cada zona | app_config `map.unlock_cost` |
| Precio de cada juego con candado y regalo de bienvenida | app_config `desbloqueos` |
| Premios de desafíos, racha, cumpleaños y competencias | app_config `desafios`, `racha`, `cumple`, `competencias` |
| Comida (espigas por comida) | app_config `hambre.comida_espigas` |
| Misiones diarias y sus premios | tabla `mission_templates` |
| Tienda (precio) y nivel desde el que se compra | `contenido/accesorios.json` (`precio`, `nivel`) → tablas `tienda` y `accessory_catalog` |
| Nombres de las monedas y de los niveles | app_config `economy` |

Cada partida cuesta una lámpara: es la unidad del juego. Lo que se ajusta es
cuántas hay, cada cuánto se recargan y cuántas se ganan. Las cuentas de
tiempos y precios están en docs/economia.md.

## Mapa: estrellas y precio de cada mundo

- **Precio del mundo siguiente** (app_config `map.precio_estrellas`): con
  `gratis_pct` % o más de las estrellas del mundo terminado es gratis; con más
  de `medio_pct` % cuesta `precio_medio`; si no, `precio_alto`. Lo cobra
  `unlock_zone` y el cartel lo dibuja con lo que manda `precio_mundo()`.
- **Estrellas debajo de cada parada** (`assets/mapa/mapa.json`,
  `estrellas_paradas`): `ver` (prenderlas o apagarlas), `tamano` (alto de cada
  estrella), `abajo` (cuánto bajan del borde; negativo, suben) y `ancho`
  (cuánto se salen por los costados), en proporción al tamaño de la parada.
  Un mundo puede traer su propio `estrellas_paradas` para corregir solo ese.

## Intercambios entre amigos (app_config `intercambios`)

- `activo`: encendido o apagado (apagado, el botón no aparece).
- `solo_repetidos`: solo se ofrece lo que se tiene 2 o más veces (si es
  false, se puede dar la única copia y se le saca de lo puesto).
- `regalar`: si se puede dar sin pedir nada a cambio.
- `secciones`: cuáles se pueden intercambiar (vacío = todas menos estantes).
- `por_dia`: ofertas por día por jugador. `horas`: para responder.
- `misma_edad`: niños con niños y mayores con mayores.

Lo hace el servidor (tabla `intercambios`): avisa si el amigo ya lo tiene
(se puede ofrecer igual), a cambio se ofrece algo de la misma sección, y al
aceptar cruza los objetos en un solo paso. Si alguno ya no tiene lo suyo, se
cancela y nadie pierde nada. Cada paso manda una notificación que lleva a
la pantalla de intercambios (`ir`: `intercambios`).

## Niveles por Pasos (app_config `economy`)

- `niveles`: un elemento por nivel con `nombre`, `sello` (imagen de
  `assets/niveles/`) y `texto` (lo que se lee al tocar el sello). Si todos
  llevan `pasos`, esos son los Pasos para llegar a cada uno; si no, la
  fórmula con `economia.niveles.base`. Pasado el último, cada nivel extra
  pide el último salto y suma estrellas al nombre. Agregar un nivel especial
  = agregar un elemento al final.
- `levels`: solo los nombres (para la versión anterior de la app).

## Ligas de desafíos (app_config `ligas`)

- `umbrales`: perlas ganadas en total para llegar a cada uno de los 21 pasos
  (Pastorcito Bronce… Rey Oro, Diamante I, II y III). Hoy: 20, 50, 100 …
  3.650 (unos 2 años para el jugador muy activo).
- `ligas` (7 nombres) y `divisiones` (3 nombres).
- Desafío que nadie jugó en 24 horas: se vence solo (la tarea de cada 10
  minutos), desaparece de la lista y al que desafió le llega «Fulano no
  jugó».

## Ventanas del servidor (avisos con páginas y regalo)

```sql
insert into anuncios (titulo, texto, abrir, hasta, pasos, regalo) values (
  '¡Feliz Navidad!', 'Un regalo para vos', true, now() + interval '3 days',
  '[{"titulo":"¡Feliz Navidad!","texto":"Gracias por jugar","gesto":"celebrating"},
    {"titulo":"Trivia especial","texto":"Hoy la trivia paga ×3","boton":"¡Jugar!","accion":"trivia"}]',
  '{"talentos": 10, "lamparas": 1}');
```

Acciones de los botones: biblia, mapa, trivia, ruleta, minijuegos, misiones,
desafios, rebano, jugadores, comer. El regalo se cobra una vez por jugador.

## Hora, envíos y Ajustes

- `reloj.tolerancia_min`: diferencia de hora permitida antes de bloquear.
- `envios`: horas de espera tras un rechazo y envíos por día.
- `ajustes/ajustes.json` (contenido): botones de «Sobre el juego».
- `contenido/precarga.txt`: textos que el APK trae puestos.

## Semillas y retos del rebaño (app_config `semillas`)

Topes por mes, palabras por semilla, duración y frecuencia de los retos,
preguntas del examen, semillas del reto del día, mensajes de los toques,
títulos (nombre, desde cuántas semillas y color), nivel para ganar perlas y
cuántas sospechas llevan a aviso o sanción. Los pasajes del reto del día
están en la tabla `reto_dia_pasajes` (uno por día, en orden).

Sanciones: tabla `sanciones` (para levantar una: `delete from sanciones where
user_id = '…'`). Sospechas: tabla `desafio_sospechas`.

## Avisos al entrar a un lugar (`anuncios.lugar`)

Un aviso con `lugar` no sale en el inicio: sale al entrar a ese lugar,
después de su ayuda. El lugar es la clave de `guias.json` (`historias`,
`rebano`, `mapa`, `juego:honda`…) o `juego:*` para cualquier juego. Con
`cada_vez = true` sale en cada visita (una vez por sesión) mientras esté
activo; si no, una sola vez. Puede traer páginas, imagen y regalo como los
demás.

```sql
insert into anuncios (titulo, texto, lugar, cada_vez, hasta)
values ('¡Historias nuevas!', 'Ya están las de Pablo.', 'historias', false, now() + interval '7 days');
```

## Misiones secretas (tabla `misiones_secretas`)

Una misión extra en una zona de la Aventura. Mientras está activa se ve un
«!» que salta en el botón Aventura, en el lugar del mapa general y sobre el
mapa de la zona. Con `notificar` (por defecto sí) llega una notificación que
lleva directo a la zona. Se juega como una parada (`parada` = cuál, 0 la
primera) sin gastar Lámpara; el premio se cobra una vez, con al menos una
estrella. `x`, `y` (0 a 1) ubican el «!» en el mapa de la zona; sin dato, va
junto a su parada.

```sql
insert into misiones_secretas (zona, parada, titulo, texto, talentos, espigas, lamparas, hasta)
values ('egipto', 2, 'El sueño perdido', 'José necesita tu ayuda.', 10, 30, 1, now() + interval '3 days');
```

## Voz (assets/voz/voz.json)

Cada jugador elige en Ajustes → Voz de la ovejita la velocidad y una voz de
su teléfono. `telefono.forzar: true` hace que valga lo del archivo para
todos.

- `por_personaje`: la voz de cada mascota. Ejemplo:
  `{"ovejita": {"voz": 3}, "ovejito": {"voz": 9}}`. `voz` es el número que
  se ve en Ajustes → Voz (cambia según el teléfono; si no tiene tantas, usa
  la general). También `nombre` (exacto), `tono`, `velocidad` y
  `voz_servicio`. Lo que el jugador elige en Ajustes gana, salvo con
  `telefono.forzar`.

## Letra sobre el cielo de noche (assets/temas/temas.json, bloque `noche`)

`texto` y `texto_suave`: color de la letra que va directo sobre el fondo de
noche en el tema de niños. Los textos sobre el fondo usan `TextoFondo`.

## Donaciones y pagos (assets/donaciones/donaciones.json)

Con `"activo": true` aparece en Ajustes el botón (`boton`) que abre la
pantalla con el título, el texto y los métodos (dato para copiar, enlace de
pago, QR). Un aviso lleva ahí con una página que tenga
`"boton": "Donar", "accion": "donar"`, también los avisos que salen al
entrar a un juego.

## Llevar a cualquier lugar del juego

Lo mismo sirve para el botón de una página de aviso o de guía
(`"boton": "Ver", "accion": "<destino>"`) y para una notificación (datos
`{"ir": "<destino>"}`). Destinos:

- `biblia`, `lampara` (leer con lamparita), `historias`, `album`, `logros`
- `mapa`, `zona:<id>` (ej. `zona:egipto`), `misiones`
- `jugar` (minijuegos), `juego:<id>` (ej. `juego:honda`), `trivia`, `ruleta`
- `rebano`, `mensajes_rebano`, `amigos`, `jugadores`, `mensajes`,
  `desafios`, `ranking`, `liga_sabiduria`
- `armario`, `tienda`, `intercambios`, `comer`, `gestos`
- `perfil`, `nombre` (abre el cambio de nombre), `temas`, `voz`, `ajustes`,
  `padres`, `avisos`, `guia`, `info`
- `donar`, `enlace:https://…` (abre una página afuera)

### Destinos exactos de los avisos y las notificaciones

Todo aviso (`avisos.datos`) y toda notificación del teléfono
(`notificaciones.datos`) lleva un `destino` que calcula el servidor
(`public._destino`; el trigger `notificaciones_destino` lo agrega si falta).
La app solo obedece: tocar el aviso, la campanita, la notificación con el
juego cerrado o el cartel «Ver» lleva exactamente a eso. Forma: `tipo:id[,id…]`.

- `logro:<id>[,<id>…]`: la medalla (o estrellita) dentro del grupo del logro
- `accesorio:<id>`: el armario, en la pestaña del accesorio, con ¡Nuevo!
- `amistad:<usuario>`: Jugadores, con la solicitud resaltada para aceptar o rechazar
- `desafio:<n>`, `rebano_invitacion:<id>`, `rebano_solicitud:<id>`,
  `mensajes:<usuario>`, `mensajes_rebano`, `zona:<id>`, `retos`, `avisos`, `juego:<id>`

Un aviso nuevo con otro tipo: si trae `datos.destino`, manda ese; si no, el
servidor lo deduce del tipo; lo demás va a `avisos`.

Notificación a todos para que cambien el nombre:

```sql
insert into notificaciones (user_id, titulo, cuerpo, datos)
select user_id, '¡Elegí tu nombre!', 'Tocá para ponerle tu nombre de jugador.', '{"ir": "nombre"}'
from profiles;
```

## Logros

`contenido/recursos/assets/logros/logros.json` (el flujo Contenido lo copia a
`app_config.logros`). Cada logro: `id`, `grupo`, `nombre`, `texto`, `cuenta`,
`meta`, `premio`, `medalla` opcional y `apagado` opcional. `premio` puede
ser un número (talentos) o un premio completo (ver «Premios»). Cuentas:
zonas, historias, capitulos, correctas, racha, pasos, desafios_ganados,
revanchas_ganadas, accesorios, estantes, amigos, intercambios, rebano.
El servidor (`logros_estado`, `_logros_revisar`) cuenta, da el logro una sola
vez, paga y avisa. Medallas: `assets/logros/<grupo>.png` o la del logro; sin
imagen se ve una estrella. `barrer: true` revisa cada 10 minutos a los que
jugaron (se prende cuando todos tienen la app con los logros nuevos).

## Textos con valores (una sola fuente)

Ningún texto lleva un número o nombre de la economía escrito a mano. Se usa
`{{clave.ruta}}` de `app_config` (listas desde 0), por ejemplo
`{{rebanos.rangos.4.desde}}` → «35.000» o `{{ligas.ligas.6}}` → «Diamante».

- Ayudas y guías (`contenido/…/*.json`): `scripts/valores.py` los rellena al
  publicar (tarea Contenido, que corre también después de cada migración) y al
  armar la precarga del APK. Si una clave no existe, la publicación frena.
- Mensajes del servidor (`mensajes_servidor`): `mensajes_motivos()` los manda
  ya rellenos. Los textos de la app con números viven ahí (`texto_…`).
- Página web: `web_valores()` (zonas, historias, lecturas, versión) y la fecha
  de las políticas sale del último cambio de cada página en GitHub; la versión
  publicada, de la última publicación.

## Interfaz: textos, botones y pantallas (sin compilar)

`contenido/recursos/assets/interfaz/interfaz.json` (viene en el APK como
precarga y se actualiza por hash al abrir el juego; sin internet usa la
última copia o el texto de fábrica):

- `textos`: cada texto de las pantallas por su clave
  (`rebano.acciones.invitar_a_un_amigo`). Admite `{{valores}}`.
- `botones`: cada botón por su id → `oculto`, `apagado` + `mensaje`,
  `texto`, `accion` (como los avisos: `biblia`, `juego:honda`,
  `enlace:https://…`).
- `pantallas`: por nombre de clase (`RebanoScreen`, `HondaGame`…) →
  `apagada` + `mensaje` («vuelve pronto»), `escala_texto` (0,7 a 1,5).

Lo nuevo de la app se anota con `python scripts/interfaz_inventario.py`
(respeta lo ya editado). La prueba `app/test/interfaz_test.dart` falla si
falta algo.

## Todo lo visual desde el servidor (piezas)

Desde la app 1.0.14, cualquier pieza con id (botones, secciones de
pantallas, partes del inicio y de la barra) y cualquier dibujo se cambian
desde `contenido/recursos/assets/interfaz/interfaz.json`, sin compilar:

- `botones.<id>`: `oculto`, `apagado`, `mensaje` (+ `titulo`, `aviso`),
  `texto`, `accion`, `escala`, `mover` [x, y], `girar`, `opacidad`,
  `imagen`, `latido`, `latido_segundos`, `girando`. Una pieza que no hacía
  nada se vuelve tocable si trae `accion` o `mensaje`.
- Ids: los de la lista `botones`; `NombreDePantalla.seccion`; en el inicio
  `inicio.ovejita`, `inicio.nombre`, `inicio.panza`, `inicio.liga`,
  `inicio.espigas`, `inicio.talentos`, `inicio.lamparas`, `inicio.barra`,
  `inicio.barra.<id>`, `inicio.boton.<id>`, `inicio.arriba.<id>`,
  `inicio.modo.<clave>`.
- `imagenes.<assets/…png>`: lo mismo para todas las veces que se usa ese
  dibujo (por ejemplo cambiar un ícono por otro en todo el juego).
- Textos: todos van con `Interfaz.t` o `Interfaz.f` (con huecos `{1}`,
  `{2}`). Quedan fuera solo los nombres de la economía (vienen de
  app_config) y el crédito legal de la Biblia.

## Premios (lo mismo para logros, retos y lo que venga)

```json
{"talentos": 5, "espigas": 10, "lamparas": 1, "accesorio": "turbante-dorado"}
```

También `"accesorios": ["a", "b"]`. Un número suelto son talentos. El
servidor lo entrega (`_dar_premio`) y la app lo muestra con sus íconos y el
dibujo del accesorio. Un accesorio que no está en el catálogo no se entrega.
Un accesorio sin `precio` y fuera de las carpetas de zona solo se consigue
como premio: así se hacen los exclusivos (dorados, de temporada).

## Retos (tabla `retos`)

Un reto con premio, con fechas. La app lo muestra en la pantalla Retos
(destino `retos`, para un botón de diseno.json o un aviso con
`"accion": "retos"`) y lo festeja al terminar la partida que lo cumple.

- `juego`: id del juego (`rompecabezas`, `honda`…), tipo (`trivia`,
  `parada`, `girar`, `minijuego`) o `todos`.
- `cuenta`: `partidas` (cuántas partidas que cumplan) o `suma` (suma el
  `dato` de todas).
- `dato`, `minimo`, `maximo`: el dato de la partida (`errores`, `aciertos`,
  `estrellas`, `corazones`, `vidas`… ver app_config `partida_datos`) y su
  rango para que la partida cuente.
- `meta`, `premio`, `desde`, `hasta`, `edades`, `ir` (a dónde lleva
  «¡Jugar!»), `orden`, `activo`.

Pasada la fecha ya no se puede ganar; para repetirlo se carga de nuevo.
Para que salte al entrar al juego, se acompaña con un aviso (`anuncios`,
`abrir = true`, botón con `"accion": "retos"`) y `notificar` para el teléfono.

```sql
-- Hoy: 5 rompecabezas y gana el turbante dorado.
insert into retos (titulo, texto, juego, meta, premio, hasta, ir)
values ('Día del rompecabezas', 'Juega 5 rompecabezas hoy', 'rompecabezas', 5,
        '{"accesorio": "turbante-dorado"}', now() + interval '1 day', 'juego:rompecabezas');

-- La trivia sin equivocarte, 3 veces esta semana.
insert into retos (titulo, juego, dato, maximo, meta, premio, hasta, ir)
values ('Trivia perfecta', 'trivia', 'errores', 0, 3,
        '{"talentos": 20, "espigas": 30}', now() + interval '7 days', 'trivia');

-- Junta 50 aciertos en la semana.
insert into retos (titulo, juego, cuenta, dato, meta, premio, hasta)
values ('50 aciertos', 'trivia', 'suma', 'aciertos', 50, '{"lamparas": 2}',
        now() + interval '7 days');
```

## Tiempo de juego y versión (panel)

El latido de la app (`ping_presence`, cada 90 s) trae la versión instalada y
suma a cada día el rato seguido (`conexiones_dia`). El panel lo muestra en
cada jugador y en la pestaña Conexiones (`panel_conexiones`).
