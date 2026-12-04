-- La economía se ajusta desde app_config: niveles y lámparas.

-- Niveles: con base 100, el nivel 7 empieza en 4200 Pasos.
select pg_temp.debe(public.level_for_steps(4199) = 6 and public.level_for_steps(4200) = 7,
                    'niveles con la base de siempre');
-- Con base 50, los niveles llegan el doble de rápido.
update public.app_config set value = jsonb_set(value, '{niveles,base}', '50') where key = 'economia';
select pg_temp.debe(public.level_for_steps(2100) = 7, 'la base de los niveles sale del servidor');

-- Lámparas: un jugador nuevo arranca con el tope del servidor y la app
-- recibe tope y recarga.
update public.app_config set value = jsonb_set(jsonb_set(value, '{lamparas,max}', '8'),
                                                '{lamparas,recarga_min}', '20')
where key = 'economia';
select pg_temp.como(:'caro');
select pg_temp.debe((public.my_wallet()).lamps = 8, 'arranca con las lámparas llenas');
select pg_temp.debe((public.lamp_info(public.my_wallet()) ->> 'lamps_max')::integer = 8,
                    'el tope de lámparas sale del servidor');
select pg_temp.debe((public.lamp_info(public.my_wallet()) ->> 'lamps_recarga')::integer = 1200,
                    'la recarga sale del servidor');

-- Lámparas por lectura: el valor existe y se puede cambiar.
reset role;
select pg_temp.debe((select (value ->> 'por_lectura')::integer from public.app_config where key = 'lamparas') = 1,
                    'una lámpara por lectura por defecto');
