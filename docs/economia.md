# Economía de Ovi: tiempos y precios

Cuentas hechas con los valores del servidor del 4 de diciembre de 2026
(`app_config`: economia, minigames, map, lamparas, desafios, racha,
competencias). El modelo está en `scripts/economia_modelo.py`: si cambia un
valor, se corre de nuevo y se ajustan los precios en `contenido/accesorios.json`.

## Tres tipos de jugador

| | Constante | Regular | Ocasional |
|---|---|---|---|
| Juega | 45 min, todos los días | 25 min, 6 días por semana | 15 min, 4 días por semana |
| Lámparas por día que juega | ~17 | ~9 | ~7 |
| Talentos por día (promedio) | ~22 | ~12 | ~4 |
| Talentos por año | ~8.400 | ~4.700 | ~1.750 |
| Pasos por día (sin la historia) | ~150 | ~110 | ~60 |

De dónde salen los talentos de cada día: minijuegos (hasta 12, 3 por
partida), misiones diarias (3, promedio 1 talento cada una), desafíos
(promedio 5), competencias del rebaño (4 por mes, ~25 de premio) y premios de
racha (35 cada 30 días seguidos).

## Modo historia

99 paradas en 17 zonas. Cada parada gasta una lámpara (como toda partida) y
se gana con al menos una estrella (se calcula que se gana 85 de cada 100
intentos). Abrir cada zona cuesta 5 talentos (80 en total).

| | Constante | Regular | Ocasional |
|---|---|---|---|
| Paradas nuevas por día | ~11 | ~5 | ~4 |
| Días de juego | ~9 | ~18 | ~24 |
| **Tiempo para terminarla** | **~1,5 semanas** | **~3 semanas** | **~6 semanas** |
| Talentos que deja | ~200 | ~190 | ~180 |

Lo que más frena la historia son las lámparas: 5 que se recargan una cada
30 minutos, más las que dan la lectura de la Biblia y algunas misiones. La
historia es la parte más corta del juego; para que dure más se puede limitar
cuántas paradas nuevas se juegan por día o sumar zonas.

## Estantes

- Ninguno viene regalado. Los 2 primeros se pueden comprar desde el
  principio; los demás se abren por nivel (los Pasos) y además cuestan
  talentos.
- El total está pensado para que el jugador constante los tenga todos en
  ~12 meses, el regular en ~21 meses y el ocasional nunca del todo (casi
  5 años).
- Fórmula: lo gastado hasta el estante k es `T · (k/15)²`, con `T` = lo que
  gana el constante en un año menos los otros gastos (zonas, juegos con
  candado y piedras de la honda: ~420). Cada precio es la diferencia,
  redondeado.
- El nivel de cada uno es el que alcanza el jugador regular cuando ya juntó
  esos talentos (un poco antes, para no frenar al constante).

| Estante | Lugares | Precio | Nivel |
|---|---|---|---|
| 1 Estantito de madera | 2 | 35 | 1 |
| 2 Repisa del techito | 3 | 110 | 1 |
| 3 Casillero cuadrado | 4 | 180 | 7 |
| 4 Nicho de barro | 4 | 250 | 9 |
| 5 Repisa blanca y lila | 4 | 325 | 10 |
| 6 Estante del hogar | 6 | 400 | 11 |
| 7 Estante del carpintero | 6 | 450 | 13 |
| 8 Estante del templo | 6 | 525 | 14 |
| 9 Estante con cajoncitos | 8 | 600 | 16 |
| 10 Vitrina del jardín | 9 | 675 | 17 |
| 11 Ropero de puertas | 8 | 750 | 19 |
| 12 Gran estante tallado | 12 | 825 | 21 |
| 13 Vitrina blanca y dorada | 12 | 900 | 22 |
| 14 Pared de estantes | 16 | 950 | 24 |
| 15 Vitrina real de oro | 16 | 1.050 | 25 |
| **Total** | **116** | **8.025** | |

Precio y nivel están en `contenido/accesorios.json` (`precio`, `nivel`); el
servidor no deja comprar antes del nivel (`tienda_comprar` → `nivel`).

## Qué revisar cuando haya jugadores

Las cuentas usan supuestos (minutos por día, desafíos, rebaño). Con datos
reales se mide cuántos talentos gana por día la mitad de los jugadores y el
10 % que más juega, y se corre el modelo con esos números.

## Rebaños: rangos (perlas) y títulos (semillas)

Fórmula: `umbral = ritmo del rebaño de referencia por día × días que queremos
que le cueste`, (los mínimos de miembros activos quedaron en 0: al rebaño solo le suma lo ganado estando en él; antes se pedían activos que entraron al
juego en los últimos 14 días, `rebanos.activos_dias`). Si dejan de jugar, el
rebaño baja; el historial (`rebano_historial`) guarda lo más alto que
alcanzó. Las semillas cuentan solo mientras quien las sembró sigue en el
rebaño (y desde que entró); si se va, se restan y nadie se las lleva.
Modelo: `scripts/economia_rebanos.py`.

| Rango | Perlas | Activos | Fuerte | Típico |
|---|---|---|---|---|
| Aprisco | 1.000 | 5 | 18 días | 1 mes |
| Pradera | 5.000 | 10 | 3 meses | 5,6 meses |
| Valle | 15.000 | 15 | 9 meses | 1,4 años |
| Monte Sion | 35.000 | 20 | 1,7 años | 3,3 años |

| Título | Semillas | Activos | Fuerte | Típico |
|---|---|---|---|---|
| Cultivadores | 100.000 | 5 | 20 días | 1 mes |
| Cosechadores | 500.000 | 10 | 3,4 meses | 5,7 meses |
| Sabios | 1.500.000 | 15 | 10 meses | 1,4 años |
| Fieles | 3.500.000 | 20 | 2 años | 3,3 años |

Fuerte: 20 miembros (6 muy activos, 8 constantes, 6 regulares). Típico: 20
(2 muy activos, 4 constantes, 8 regulares, 6 ocasionales). Un rebaño chico
no pasa del nivel que permiten sus miembros activos.

## Tienda de accesorios (diciembre 2026)

Meta: quien juega regular (unos 12 talentos por día) se compra uno o dos
accesorios por día; el constante (~22), dos o tres; el ocasional (~4), uno
cada dos o tres días. Los estantes siguen con su escala (35 a 1.050).

| Tipo | Precio | Ejemplos |
|---|---|---|
| Común | 10 | gafas |
| Medio | 12 | gorros, gorras, sombreros |
| Bufandas | 10 | bufandas |
| Túnicas | 15 | túnicas |
| Especial | 20 | corona con joyas, galera, turbante morado |

Lo que se gana en logros, retos y zonas no se vende nunca (`especiales/`,
`bloqueados/`). Lo de la tienda se puede comprar más de una vez para
intercambiar; los estantes, uno de cada uno.
