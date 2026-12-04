-- Rebaños: el rango pide miembros activos, las semillas de quien se va dejan
-- de contar y el historial guarda lo más alto que alcanzó.
select pg_temp.como(:'ana');
select (public.rebano_crear('Los Pastores') ->> 'id')::bigint as reb \gset
insert into public.presence (user_id, last_seen) values (:'ana', now())
on conflict (user_id) do update set last_seen = now();
insert into public.presence (user_id, last_seen) values (:'caro', now())
on conflict (user_id) do update set last_seen = now();

-- Si se pide un mínimo de activos (hoy está en 0), con uno solo no pasa.
update public.app_config set value = jsonb_set(value, '{rangos,1,miembros}', '5') where key = 'rebanos';
update public.rebanos set perlas = 40000 where id = :reb;
select pg_temp.debe(public._rebano_rango_de(:reb) = 1, 'sin 5 activos no sube');
update public.app_config set value = jsonb_set(value, '{rangos,1,miembros}', '1') where key = 'rebanos';
select pg_temp.debe(public._rebano_rango_de(:reb) = 5, 'con los activos que pide, sube hasta donde le dan las perlas');
-- Si deja de entrar, baja.
update public.presence set last_seen = now() - interval '30 days' where user_id = :'ana';
select pg_temp.debe(public._rebano_rango_de(:reb) = 1, 'si dejan de jugar, baja');
update public.presence set last_seen = now() where user_id = :'ana';

-- Caro entra y siembra; al irse, sus semillas dejan de contar.
insert into public.rebano_miembros (rebano_id, user_id) values (:reb, :'caro');
insert into public.semillas_log (user_id, rebano_id, origen, cantidad) values
  (:'ana', :reb, 'reto', 300), (:'caro', :reb, 'reto', 700);
select pg_temp.debe(public._rebano_semillas(:reb, false) = 1000, 'suma las de los dos');
delete from public.rebano_miembros where user_id = :'caro';
select pg_temp.debe(public._rebano_semillas(:reb, false) = 300, 'las de quien se fue no cuentan');
-- Si vuelve, empieza de cero en ese rebaño.
insert into public.rebano_miembros (rebano_id, user_id) values (:reb, :'caro');
select pg_temp.debe(public._rebano_semillas(:reb, false) = 300, 'al volver empieza de cero');

-- El historial recuerda lo más alto.
select pg_temp.debe((public.rebano_historial(:reb) ->> 'semillas_max')::int = 1000, 'récord de semillas');
select pg_temp.debe((public.rebano_historial(:reb) ->> 'perlas_max')::int = 40000, 'récord de perlas');
select pg_temp.debe((public.rebano_historial(:reb) ->> 'rango_max')::int = 5, 'rango más alto que alcanzó');
select pg_temp.debe((public.rebano_historial(:reb) ->> 'rango')::int = 5, 'y cómo está hoy');
select pg_temp.debe((public.rebano_ver(:reb) ->> 'rango') is not null, 'la ficha sigue andando');
select pg_temp.debe(public.rebano_ranking() is not null and public.liga_sabiduria() is not null, 'rankings andan');

-- Con la configuración de hoy (sin mínimo de activos), uno chico sube por
-- lo que junta.
update public.app_config set value = jsonb_set(value, '{rangos,1,miembros}', '0') where key = 'rebanos';
update public.presence set last_seen = now() - interval '30 days' where user_id in (:'ana', :'caro');
select pg_temp.debe(public._rebano_rango_de(:reb) >= 2, 'sin mínimo, sube por sus perlas');
-- Al entrar no trae sus perlas de antes.
select pg_temp.debe((select perlas from public.rebano_miembros where user_id = :'caro') = 0, 'entra con 0 perlas para el rebaño');
