-- Cambiar de rango de edad saca del rebaño, y volver te devuelve a él.
reset role;

-- La cuenta de Ana tiene 3 horas, que es la ventana donde se puede probar
-- esto sin PIN: un cambio en la primera hora no cuenta para la espera (hecho
-- a propósito, para el que se equivoca al registrarse) y pasadas las 24 ya
-- hace falta el PIN de los padres.
update public.profiles set created_at = now() - interval '3 hours' where user_id = :'ana';

-- Ana (adulta) arma un rebaño y gana una perla jugando.
select pg_temp.como(:'ana');
create temp table reb as select public.rebano_crear('Los valientes') v;
select pg_temp.debe(((select v from reb) ->> 'ok')::boolean, 'Ana crea su rebaño');
reset role;
create temp table rid as select (select (v ->> 'id')::bigint from reb) id;
grant all on rid to public;

-- Caro entra también: si Ana queda sola, al salir el rebaño se borra entero y
-- no habría nada que medir.
select public._rebano_entrar(:'caro', (select id from rid));
select pg_temp.debe((select count(*) from public.rebano_miembros
                      where rebano_id = (select id from rid)) = 2,
  'el rebaño tiene dos miembros');

select public._desafio_perla(:'ana');
select pg_temp.debe((select perlas from public.rebanos where id = (select id from rid)) = 1,
  'su perla le suma al rebaño');
select pg_temp.debe((select ganadas from public.perlas where user_id = :'ana' and grupo = 'mayores') = 1,
  'y también a ella, en su rango') ;

-- Se pasa a niños: sale del rebaño y el rebaño baja.
select pg_temp.como(:'ana');
select pg_temp.debe((public.change_age_group(null, 'kids_7_11') ->> 'ok')::boolean,
  'Ana se pasa al rango de niños');
reset role;
select pg_temp.debe(public._rebano_de(:'ana') is null,
  'ya no está en el rebaño: cambiar de rango es salir');
select pg_temp.debe((select perlas from public.rebanos where id = (select id from rid)) = 0,
  'y el rebaño perdió las perlas que ella había aportado');
select pg_temp.debe((select count(*) from public.rebano_dormido where user_id = :'ana') = 1,
  'pero queda anotado a qué rebaño volver');

-- Jugando como niña no le suma nada a su rebaño de adultos.
select public._desafio_perla(:'ana');
select pg_temp.debe((select perlas from public.rebanos where id = (select id from rid)) = 0,
  'desde el otro rango no le suma ni una perla a su rebaño viejo');
select pg_temp.debe((select ganadas from public.perlas where user_id = :'ana' and grupo = 'ninos') = 1,
  'esa perla va a su cuenta de niños, que es otra');
select pg_temp.debe((select ganadas from public.perlas where user_id = :'ana' and grupo = 'mayores') = 1,
  'y las de adulta quedan guardadas, intactas');

-- Vuelve a adultos: entra sola al rebaño.
update public.profiles set edad_cambiada = now() - interval '9 days' where user_id = :'ana';
select pg_temp.como(:'ana');
select pg_temp.debe((public.change_age_group(null, 'adults') ->> 'ok')::boolean, 'Ana vuelve a adultos');
reset role;
select pg_temp.debe(public._rebano_de(:'ana') = (select id from rid),
  'y entra sola a su rebaño, sin pedir permiso');
select pg_temp.debe((select count(*) from public.rebano_dormido where user_id = :'ana') = 0,
  'la anotación se borra: ya volvió');

-- El freno de las 48 horas.
select pg_temp.como(:'ana');
create temp table r2 as select public.change_age_group(null, 'kids_7_11') v;
select pg_temp.debe(((select v from r2) ->> 'reason') = 'espera',
  'no puede volver a cambiar enseguida: hay que esperar');
select pg_temp.debe(((select v from r2) ->> 'libre_desde') is not null,
  'y le dice desde cuándo');
reset role;
select pg_temp.debe((select (value -> 'edad' ->> 'dias_entre_cambios')::int from public.app_config
                      where key = 'economia') = 7,
  'la espera son 7 días');
-- El aviso no lleva el número a mano: lo saca de app_config, así que cambiar
-- la espera no obliga a reescribir el texto.
select pg_temp.debe((select texto from public.mensajes_servidor where motivo = 'espera')
                      like '%{{economia.edad.dias_entre_cambios}}%',
  'el aviso toma los días del servidor, no escritos a mano');

-- Si el rebaño se llenó mientras no estaba, se queda afuera.
update public.profiles set edad_cambiada = now() - interval '9 days' where user_id = :'ana';
select pg_temp.como(:'ana');
select public.change_age_group(null, 'kids_7_11');
reset role;
-- Se llena el rebaño con jugadores de mentira hasta el tope.
do $$
declare
  tope int := coalesce((public._rebano_cfg() ->> 'max_miembros')::integer, 20);
  falta int;
  nuevo uuid;
begin
  select tope - count(*) into falta from public.rebano_miembros
   where rebano_id = (select id from rid);
  while falta > 0 loop
    nuevo := gen_random_uuid();
    insert into auth.users (id, email) values (nuevo, nuevo::text || '@x');
    insert into public.profiles (user_id, display_name, age_group)
    values (nuevo, 'Relleno' || falta, 'adults');
    insert into public.rebano_miembros (rebano_id, user_id)
    values ((select id from rid), nuevo);
    falta := falta - 1;
  end loop;
end $$;

update public.profiles set edad_cambiada = now() - interval '9 days' where user_id = :'ana';
select pg_temp.como(:'ana');
select public.change_age_group(null, 'adults');
reset role;
select pg_temp.debe(public._rebano_de(:'ana') is null,
  'si el rebaño se llenó mientras no estaba, queda sin rebaño');
select pg_temp.debe((select count(*) from public.rebano_dormido where user_id = :'ana') = 0,
  'y no le queda el lugar guardado para siempre');
