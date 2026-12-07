-- El creador prueba el juego con todo desbloqueado: no puede aparecer en la
-- lista de jugadores, ni en el ranking, ni se le puede entrar al perfil.

-- Ana queda como la que prueba (por correo, como ya funcionaba testers).
update public.app_config set value = '["ana@x"]'::jsonb
 where key = 'testers';
insert into public.app_config (key, value, description)
select 'testers', '["ana@x"]'::jsonb, 'Correos que prueban el juego.'
 where not exists (select 1 from public.app_config where key = 'testers');

select pg_temp.debe(
  public._fuera_de_competencia(:'ana'),
  'la cuenta que prueba queda fuera de competencia');
select pg_temp.debe(
  not public._fuera_de_competencia(:'beto'),
  'un jugador cualquiera no');

-- Las dos juegan y ganan perlas, para entrar al ranking.
insert into public.perlas (user_id, grupo, ganadas) values
  (:'ana', public._grupo_edad(:'ana'), 500),
  (:'beto', public._grupo_edad(:'beto'), 10)
on conflict (user_id, grupo) do update set ganadas = excluded.ganadas;

select pg_temp.como(:'beto');

-- En la lista de jugadores.
select pg_temp.debe(
  not exists (select 1 from public.list_players() where pid = :'ana'),
  'el creador no sale en la lista de jugadores');
select pg_temp.debe(
  exists (select 1 from public.list_players() where pid = :'beto'),
  'los demás sí salen');
select pg_temp.debe(
  not exists (select 1 from public.buscar_jugadores('Ana') where pid = :'ana'),
  'buscándolo por nombre tampoco aparece');

-- En el ranking.
select pg_temp.debe(
  not exists (
    select 1 from jsonb_array_elements(
      public.ranking_liga() -> 'lista') f
    where f ->> 'pid' = :'ana'),
  'el creador no entra en el ranking, aunque tenga más perlas que nadie');
select pg_temp.debe(
  exists (
    select 1 from jsonb_array_elements(
      public.ranking_liga() -> 'lista') f
    where f ->> 'pid' = :'beto'),
  'y el ranking sigue mostrando a los jugadores');

-- En el perfil.
select pg_temp.debe(
  public.perfil_jugador(:'ana') is null,
  'al perfil del creador no se entra');
select pg_temp.debe(
  public.perfil_jugador(:'beto') is not null,
  'al de un jugador sí');

-- Pero el creador se sigue viendo a sí mismo: tiene que poder probar.
select pg_temp.como(:'ana');
select pg_temp.debe(
  public.perfil_jugador(:'ana') is not null,
  'el creador ve su propio perfil');
select pg_temp.debe(
  exists (select 1 from public.list_players() where pid = :'ana'),
  'y se ve a sí mismo en la lista');

-- Su rebaño tampoco se lista, pero el nombre queda reservado. Con Caro, que
-- es adulta como Ana: los nombres se reservan dentro de cada grupo de edad.
reset role;
insert into public.rebanos (nombre, codigo, grupo, dueno)
values ('Los Probadores', 'REB-TEST', public._grupo_edad(:'ana'), :'ana');
insert into public.rebano_miembros (rebano_id, user_id)
select id, :'ana' from public.rebanos where codigo = 'REB-TEST'
on conflict do nothing;

select pg_temp.como(:'caro');
select pg_temp.debe(
  not exists (select 1 from jsonb_array_elements(
      public.rebano_ranking() -> 'lista') f
    where f ->> 'nombre' = 'Los Probadores'),
  'el rebaño del creador no sale en el ranking de rebaños');
select pg_temp.debe(
  not exists (select 1 from jsonb_array_elements(
      public.liga_sabiduria() -> 'lista') f
    where f ->> 'nombre' = 'Los Probadores'),
  'ni en la liga de sabiduría');
select pg_temp.debe(
  (public.rebano_crear('los probadores') ->> 'reason') = 'nombre_usado',
  'pero su nombre queda reservado: nadie puede repetirlo');
