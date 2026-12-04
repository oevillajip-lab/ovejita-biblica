-- Rebaño: las semillas son un aporte y se quedan en el rebaño (también las
-- del mes) cuando alguien sale; las perlas se van con el jugador y se le
-- descuentan al rebaño. Cada título tiene su ícono y la ficha muestra semillas.
insert into public.rebanos (nombre, codigo, grupo, dueno, perlas) values ('Los Aportes', 'R-APORTE', 'mayores', :'ana', 50);
insert into public.rebano_miembros (rebano_id, user_id, unido, perlas)
  select id, u, now() - interval '2 days', p from public.rebanos,
         (values (:'ana'::uuid, 20), (:'caro'::uuid, 30)) v(u, p)
  where codigo = 'R-APORTE';
create temp table reb as select id from public.rebanos where codigo = 'R-APORTE';
insert into public.perlas (user_id, grupo, ganadas) values (:'caro', 'mayores', 30)
  on conflict (user_id, grupo) do update set ganadas = 30;
insert into public.semillas_log (user_id, rebano_id, origen, cantidad)
  select :'ana'::uuid, id, 'dia', 100 from reb union all
  select :'caro'::uuid, id, 'dia', 250 from reb;

-- La ficha la ve cualquiera del mismo grupo, con semillas, título e ícono.
select pg_temp.como(:'ana');
create temp table v1 as select public.rebano_ver((select id from reb)) v;
select pg_temp.debe(((select v from v1) ->> 'semillas')::int = 350, 'la ficha suma las semillas de siempre');
select pg_temp.debe(((select v from v1) ->> 'semillas_mes')::int = 350, 'la ficha suma las semillas del mes');
select pg_temp.debe((select v from v1) -> 'titulo' ->> 'icono' = 'assets/rebanos/titulos/sembradores.png',
  'el título trae su ícono');
select pg_temp.debe((select (m ->> 'semillas')::int from v1, jsonb_array_elements(v -> 'miembros') m
                     where m ->> 'pid' = :'caro') = 250, 'cada miembro muestra sus semillas');

-- Caro sale: sus semillas dejan de contar para el rebaño (no se las lleva) y
-- sus perlas se van con ella.
select pg_temp.como(:'caro');
select public.rebano_salir();
reset role;
select pg_temp.debe(not exists (select 1 from public.rebano_miembros where user_id = :'caro'), 'Caro salió');
select pg_temp.debe(public._rebano_semillas((select id from reb), true) = 100, 'las semillas del mes de Caro ya no cuentan');
select pg_temp.debe(public._rebano_semillas((select id from reb), false) = 100, 'las semillas de siempre de Caro ya no cuentan');
select pg_temp.debe((select perlas from public.rebanos where codigo = 'R-APORTE') = 20,
  'las perlas de Caro se descuentan del rebaño');
select pg_temp.debe((select ganadas from public.perlas where user_id = :'caro' and grupo = 'mayores') = 30,
  'Caro conserva sus perlas');
select pg_temp.como(:'ana');
select pg_temp.debe((select (l ->> 'semillas')::int from jsonb_array_elements(public.liga_sabiduria(false) -> 'lista') l
                     where (l ->> 'id')::bigint = (select id from reb)) = 100,
  'la Liga de Sabiduría del mes ya no cuenta lo de Caro');

-- Todos los títulos tienen ícono.
select pg_temp.debe(not exists (select 1 from jsonb_array_elements(
  (select value -> 'titulos' from public.app_config where key = 'semillas')) t where not t ? 'icono'),
  'todos los títulos tienen ícono');
