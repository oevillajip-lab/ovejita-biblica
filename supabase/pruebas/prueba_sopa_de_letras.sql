select pg_temp.abrir_todos();  -- los juegos abiertos: el candado se prueba aparte
-- Sopa de letras: la fila del juego, que arranque solo para probadores y que
-- el servidor le ponga tope a las palabras (nadie infla el récord).
reset role;

-- La fila existe, está encendida, es juego web y la ven todas las edades.
select pg_temp.debe(exists (select 1 from public.games where id = 'sopa' and enabled),
  'la sopa de letras está encendida');
select pg_temp.debe((select config -> 'web' ->> 'nombre' from public.games where id = 'sopa') = 'Sopa de letras',
  'tiene config.web: la app la abre como juego HTML, no de la app');
select pg_temp.debe((select config -> 'web' ->> 'horizontal' from public.games where id = 'sopa') = 'false',
  'se juega con el teléfono parado');
select pg_temp.debe((select count(*) from public.games, unnest(age_groups) g
                      where id = 'sopa') = 4,
  'la juegan las cuatro edades: los chicos con menos palabras');
select pg_temp.debe(jsonb_array_length((select config -> 'web' -> 'estrellas' from public.games where id = 'sopa')) = 3,
  'tiene los textos de las 3 estrellas');

-- El puntaje lo pone el servidor, con tope por minuto.
select pg_temp.debe((select value -> 'sopa' -> 'puntos' ->> 'palabra' from public.app_config where key = 'puntaje') = '30',
  'cada palabra vale lo que dice el servidor');

create temp table jugadas (quien text, id bigint);
grant all on jugadas to public;
insert into public.plays (user_id, slot, kind, game, started_at, finished_at)
values (:'ana', 'adultos', 'minijuego', 'sopa', now() - interval '1 minutes', now());
insert into jugadas select 'ana', max(id) from public.plays where user_id = :'ana';

select pg_temp.como(:'ana');
-- 900 palabras en un minuto es imposible: el tope (20 por minuto) deja 20.
create temp table r as select public.puntaje_anotar(
  (select id from jugadas where quien = 'ana'), '{"palabra": 900}') v;
select pg_temp.debe(((select v from r) ->> 'puntos')::int = 20 * 30,
  'el servidor corta las palabras infladas con el tope por minuto');

reset role;

-- Segunda vuelta: la sopa ya es para todos y los tres juegos salieron de la
-- lista sin romper la aventura ni los desafíos empezados.
select pg_temp.debe((select not solo_probadores from public.games where id = 'sopa'),
  'la sopa ya la ven todos los jugadores');
select pg_temp.debe((select not enabled from public.games where id = 'rebano'),
  'Junta tu rebaño salió de la lista: lo reemplazó la sopa');
-- Los otros dos volvieron después, solo para chicos hasta 11 (20261225330000).
select pg_temp.debe((select count(*) from public.games
                      where id in ('encuentra', 'figura') and enabled
                        and not ('adults' = any (age_groups))) = 2,
  'los otros dos volvieron, pero solo para chicos');
select pg_temp.debe((select count(*) from public.games
                      where id in ('rebano', 'encuentra', 'figura')) = 3,
  'sus filas siguen ahí: la aventura los abre igual y nadie pierde lo ganado');
select pg_temp.debe(not exists (
    select 1 from public.app_config, jsonb_array_elements(value -> 'juegos') j
     where key = 'desafios' and j ->> 'id' = 'rebano'),
  'ya no se puede desafiar a Junta tu rebaño');
select pg_temp.debe(public._desafio_es_mini('rebano'),
  'pero un desafío de rebaño ya empezado se puede terminar');
select pg_temp.debe((select count(*) from public.app_config, jsonb_array_elements(value -> 'juegos') j
                      where key = 'desafios') >= 6,
  'quedan los demás juegos de desafío');

-- Tercera vuelta: la sopa se puede desafiar desde «Mi liga».
select pg_temp.debe(public._desafio_juego_ok('sopa'),
  'la sopa aparece en la lista de juegos para desafiar');
select pg_temp.debe(public._desafio_es_mini('sopa'),
  'cuenta como minijuego: los dos juegan la misma partida');
select pg_temp.debe((select j ->> 'marca' from public.app_config, jsonb_array_elements(value -> 'juegos') j
                      where key = 'desafios' and j ->> 'id' = 'sopa') = 'puntos',
  'se gana por palabras encontradas');
-- No está entre los juegos con cuenta propia, así que la puntúa la regla
-- general. Si alguna vez se le pone una cuenta aparte, esta prueba avisa.
select pg_temp.debe('sopa' not in ('honda', 'laberinto', 'memoria', 'bloques'),
  'la puntúa la regla general del servidor, sin reglas nuevas');

-- El desafío de la sopa tiene sus ajustes: el nivel lo pone el servidor,
-- igual para los dos, porque dentro de un grupo de edad uno puede estar en
-- nivel 1 y el otro en 14 (la única regla es la edad, no el nivel).
select pg_temp.debe((select value -> 'minijuegos' -> 'sopa' ->> 'nivel' from public.app_config
                      where key = 'desafios') is not null,
  'el desafío de la sopa tiene un nivel fijo del servidor');
select pg_temp.debe((select (value -> 'minijuegos' -> 'sopa' ->> 'max_seg')::int from public.app_config
                      where key = 'desafios') between 60 and 900,
  'y un tope de tiempo que el servidor controla');

-- Desafiar de verdad a la sopa: que el servidor lo acepte y no reviente.
-- (En el teléfono salía «Necesitas conexión», que es lo que muestra la app
-- cuando la llamada al servidor falla, sin decir por qué.)
select pg_temp.como(:'ana');
create temp table des as select public.desafio_crear(
  (select user_id from public.profiles where user_id = :'caro'), 'sopa') v;
select pg_temp.debe(((select v from des) ->> 'ok')::boolean,
  'Ana puede desafiar a Caro a la sopa de letras');

-- Y que el desempate sea por TIEMPO. Pasó de verdad: dos jugadores con las
-- mismas palabras empataban «hasta en los segundos», porque la sopa mandaba
-- extra en 0 y la cuenta del servidor (palabras x 1000 + 999 - extra) daba
-- el mismo número. Ahora manda los segundos como extra.
create temp table idsopa as select max(id) id from public.desafios where juego = 'sopa';
grant all on idsopa to public;
select public.desafio_mini_empezar((select id from idsopa));
reset role;
-- El reloj de la pared tiene que coincidir con lo que informa el juego
-- (el servidor tolera 15 segundos): Ana dice 100 s, así que empezó hace 100.
update public.desafio_marcas set empezado = now() - interval '100 seconds'
 where desafio_id = (select id from idsopa);
select pg_temp.como(:'ana');
-- Ana: 6 palabras en 100 segundos.
select public.desafio_mini_terminar((select id from idsopa), 100000, 6, 100, true);
select pg_temp.como(:'caro');
select public.desafio_mini_empezar((select id from idsopa));
reset role;
update public.desafio_marcas set empezado = now() - interval '160 seconds'
 where desafio_id = (select id from idsopa) and user_id = :'caro';
select pg_temp.como(:'caro');
-- Caro: las MISMAS 6 palabras, pero en 160 segundos.
select public.desafio_mini_terminar((select id from idsopa), 160000, 6, 160, true);
reset role;
select pg_temp.debe(not (select empate from public.desafios where id = (select id from idsopa)),
  'con las mismas palabras ya no empatan');
select pg_temp.debe((select ganador from public.desafios where id = (select id from idsopa)) = :'ana'::uuid,
  'gana Ana, que encontró las mismas palabras en menos tiempo');
