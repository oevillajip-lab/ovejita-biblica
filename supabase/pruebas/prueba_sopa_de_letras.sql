-- Sopa de letras: la fila del juego, que arranque solo para probadores y que
-- el servidor le ponga tope a las palabras (nadie infla el récord).
reset role;

-- La fila existe, está encendida, es juego web y la ven todas las edades.
select pg_temp.debe(exists (select 1 from public.games where id = 'sopa' and enabled),
  'la sopa de letras está encendida');
select pg_temp.debe((select solo_probadores from public.games where id = 'sopa'),
  'arranca solo para probadores: nadie más la ve hasta que se largue');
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
