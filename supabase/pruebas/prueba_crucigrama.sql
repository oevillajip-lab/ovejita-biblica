select pg_temp.abrir_todos();  -- los juegos abiertos: el candado se prueba aparte
-- Crucigrama: la fila del juego, el tope del servidor y, sobre todo, que un
-- desafío se pueda GANAR y que los tres desempates funcionen en orden.
reset role;

-- La fila existe, está encendida, es juego web y la ven todas las edades.
select pg_temp.debe(exists (select 1 from public.games where id = 'crucigrama' and enabled),
  'el crucigrama está encendido');
select pg_temp.debe((select config -> 'web' ->> 'nombre' from public.games where id = 'crucigrama') = 'Crucigrama',
  'tiene config.web: la app lo abre como juego HTML, no de la app');
select pg_temp.debe((select config -> 'web' ->> 'horizontal' from public.games where id = 'crucigrama') = 'false',
  'se juega con el teléfono parado');
select pg_temp.debe((select config -> 'web' ->> 'portada' from public.games where id = 'crucigrama') is not null,
  'tiene portada: en la lista de minijuegos no sale una tarjeta vacía');
select pg_temp.debe((select count(*) from public.games, unnest(age_groups) g
                      where id = 'crucigrama') = 4,
  'lo juegan las cuatro edades: los chicos con menos palabras y más cortas');
select pg_temp.debe(jsonb_array_length((select config -> 'web' -> 'estrellas' from public.games where id = 'crucigrama')) = 3,
  'tiene los textos de las 3 estrellas');

-- El puntaje lo pone el servidor, con tope por minuto.
select pg_temp.debe((select value -> 'crucigrama' -> 'puntos' ->> 'palabra' from public.app_config where key = 'puntaje') = '50',
  'cada palabra vale lo que dice el servidor');

create temp table jugadas_c (quien text, id bigint);
grant all on jugadas_c to public;
insert into public.plays (user_id, slot, kind, game, started_at, finished_at)
values (:'ana', 'adultos', 'minijuego', 'crucigrama', now() - interval '1 minutes', now());
insert into jugadas_c select 'ana', max(id) from public.plays where user_id = :'ana';

select pg_temp.como(:'ana');
-- 900 palabras en un minuto es imposible: el tope (8 por minuto) deja 8.
create temp table rc as select public.puntaje_anotar(
  (select id from jugadas_c where quien = 'ana'), '{"palabra": 900}') v;
select pg_temp.debe(((select v from rc) ->> 'puntos')::int = 8 * 50,
  'el servidor corta las palabras infladas con el tope por minuto');
reset role;

-- Está largado a todos: lo ve cualquiera, igual que la sopa de letras.
select pg_temp.debe(not (select solo_probadores from public.games where id = 'crucigrama'),
  'el crucigrama no está en pruebas: aparece en minijuegos para todos');
select pg_temp.debe(public._desafio_juego_ok('crucigrama'),
  'y aparece en la lista de juegos para desafiar');

-- Y si algún día vuelve a pruebas, deja de poder desafiarse solo: un juego que
-- la mayoría no puede ni abrir no tiene que salir en el selector de desafíos.
update public.games set solo_probadores = true where id = 'crucigrama';
select pg_temp.debe(not public._desafio_juego_ok('crucigrama'),
  'puesto en pruebas, sale solo de la lista de desafíos');
update public.games set solo_probadores = false where id = 'crucigrama';
select pg_temp.debe(public._desafio_juego_ok('crucigrama'),
  'y vuelve a entrar al sacarlo de pruebas, sin tocar nada más');
select pg_temp.debe(public._desafio_es_mini('crucigrama'),
  'cuenta como minijuego: los dos juegan la misma partida');
select pg_temp.debe((select value -> 'minijuegos' -> 'crucigrama' ->> 'nivel' from public.app_config
                      where key = 'desafios') is not null,
  'el desafío tiene un nivel fijo del servidor, igual para los dos');
select pg_temp.debe((select (value -> 'minijuegos' -> 'crucigrama' ->> 'max_seg')::int from public.app_config
                      where key = 'desafios') between 60 and 900,
  'y un tope de tiempo que el servidor controla');

-- ---------------------------------------------------------------------
-- Primer desempate: con las mismas palabras gana el que tardó menos.
-- ---------------------------------------------------------------------
select pg_temp.como(:'ana');
create temp table desc1 as select public.desafio_crear(
  (select user_id from public.profiles where user_id = :'caro'), 'crucigrama') v;
select pg_temp.debe(((select v from desc1) ->> 'ok')::boolean,
  'Ana puede desafiar a Caro al crucigrama');

create temp table idc1 as select max(id) id from public.desafios where juego = 'crucigrama';
grant all on idc1 to public;
select public.desafio_mini_empezar((select id from idc1));
reset role;
update public.desafio_marcas set empezado = now() - interval '120 seconds'
 where desafio_id = (select id from idc1) and user_id = :'ana';
select pg_temp.como(:'ana');
-- Ana: 6 palabras en 120 segundos, sin ayudas.
select public.desafio_mini_terminar((select id from idc1), 120000, 6, 120, true,
                                    '{"palabras": 6, "ayudas": 0}');
select pg_temp.como(:'caro');
select public.desafio_mini_empezar((select id from idc1));
reset role;
update public.desafio_marcas set empezado = now() - interval '200 seconds'
 where desafio_id = (select id from idc1) and user_id = :'caro';
select pg_temp.como(:'caro');
-- Caro: las MISMAS 6 palabras, pero en 200 segundos.
select public.desafio_mini_terminar((select id from idc1), 200000, 6, 200, true,
                                    '{"palabras": 6, "ayudas": 0}');
reset role;
select pg_temp.debe(not (select empate from public.desafios where id = (select id from idc1)),
  'con las mismas palabras no empatan: desempata el tiempo');
select pg_temp.debe((select ganador from public.desafios where id = (select id from idc1)) = :'ana'::uuid,
  'gana Ana, que completó las mismas palabras en menos tiempo');

-- ---------------------------------------------------------------------
-- Segundo desempate: mismas palabras y mismo tiempo, gana el que pidió
-- menos ayudas. Es el último criterio a propósito: pedir el versículo no
-- puede hacerte perder contra alguien que completó MENOS palabras.
-- ---------------------------------------------------------------------
select pg_temp.como(:'caro');
create temp table desc2 as select public.desafio_crear(
  (select user_id from public.profiles where user_id = :'ana'), 'crucigrama') v;
select pg_temp.debe(((select v from desc2) ->> 'ok')::boolean,
  'y Caro puede devolver el desafío');
create temp table idc2 as select max(id) id from public.desafios where juego = 'crucigrama';
grant all on idc2 to public;
select public.desafio_mini_empezar((select id from idc2));
reset role;
update public.desafio_marcas set empezado = now() - interval '150 seconds'
 where desafio_id = (select id from idc2) and user_id = :'caro';
select pg_temp.como(:'caro');
-- Caro: 5 palabras en 150 s, pidiendo 4 ayudas.
select public.desafio_mini_terminar((select id from idc2), 150000, 5, 150, false,
                                    '{"palabras": 5, "ayudas": 4}');
select pg_temp.como(:'ana');
select public.desafio_mini_empezar((select id from idc2));
reset role;
update public.desafio_marcas set empezado = now() - interval '150 seconds'
 where desafio_id = (select id from idc2) and user_id = :'ana';
select pg_temp.como(:'ana');
-- Ana: las mismas 5 palabras, el mismo tiempo exacto, y una sola ayuda.
select public.desafio_mini_terminar((select id from idc2), 150000, 5, 150, false,
                                    '{"palabras": 5, "ayudas": 1}');
reset role;
select pg_temp.debe(not (select empate from public.desafios where id = (select id from idc2)),
  'con las mismas palabras y el mismo tiempo tampoco empatan');
select pg_temp.debe((select ganador from public.desafios where id = (select id from idc2)) = :'ana'::uuid,
  'gana Ana, que llegó a lo mismo pidiendo menos ayudas');

-- Y no hace falta terminarlo: completar 5 de 7 es una marca legítima. Las
-- dos partidas de arriba fueron con completo = false y valieron.
select pg_temp.debe((select count(*) from public.desafio_marcas
                      where desafio_id = (select id from idc2) and not completo) = 2,
  'una partida sin completar todas igual cuenta: solo vale menos');

-- Las ayudas salen en el resultado para que se entienda por qué ganó.
select pg_temp.debe(exists (
    select 1 from jsonb_array_elements(public._desafio_filas((select id from idc2), :'ana'::uuid)) f
     where f ->> 'id' = 'ayudas'),
  'el resultado muestra las ayudas de cada uno');
