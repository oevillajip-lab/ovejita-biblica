-- Un juego «solo probadores» lo ve la cuenta de prueba y nadie más (con
-- el rol del teléfono, así rige la regla de lectura).
reset role;
-- En Supabase el teléfono ya puede leer la tabla (permiso de fábrica); acá
-- se da igual, y la regla de lectura decide qué filas ve.
grant select on public.games to authenticated;
-- La prueba arma su caso: la pesca, marcada «solo probadores».
update public.games set solo_probadores = true where id = 'pesca_milagrosa';
update public.app_config set value = '["ana@x"]'::jsonb where key = 'testers';
insert into public.app_config (key, value, description)
select 'testers', '["ana@x"]'::jsonb, 'Correos que prueban el juego.'
 where not exists (select 1 from public.app_config where key = 'testers');

select pg_temp.como(:'ana');
set role authenticated;
select pg_temp.debe(exists (select 1 from public.games where id = 'pesca_milagrosa'),
  'la cuenta de prueba ve el juego en prueba');
select pg_temp.debe((select config -> 'web' ->> 'nombre' from public.games where id = 'pesca_milagrosa')
                    = 'La pesca milagrosa', 'con sus datos de juego web');

select pg_temp.como(:'caro');
set role authenticated;
select pg_temp.debe(not exists (select 1 from public.games where id = 'pesca_milagrosa'),
  'otra cuenta no lo ve');
select pg_temp.debe(exists (select 1 from public.games where id = 'memoria'),
  'los demás juegos se siguen viendo');

reset role;
update public.games set solo_probadores = false where id = 'pesca_milagrosa';
select pg_temp.como(:'caro');
set role authenticated;
select pg_temp.debe(exists (select 1 from public.games where id = 'pesca_milagrosa'),
  'al sacarle la marca, lo ven todos');
reset role;
select pg_temp.debe((select value -> 'pesca_milagrosa' -> 'puntos' ->> 'pez' from public.app_config
                     where key = 'puntaje') = '10', 'sus puntos están en el servidor');
select pg_temp.debe((select value -> 'pesca_milagrosa' -> 'puntos' ->> 'pez_dorado' from public.app_config
                     where key = 'puntaje') = '60', 'el pez dorado vale lo del servidor');
select pg_temp.debe((select value -> 'pesca_milagrosa' -> 'tope_min' ->> 'pez_dorado' from public.app_config
                     where key = 'puntaje') = '8', 'el pez dorado tiene tope por minuto');
select pg_temp.debe((select config -> 'web' -> 'usa' ? 'assets/juegos/mar/pesca/barca.png' from public.games
                     where id = 'pesca_milagrosa'), 'la pesca usa la barca de costado');

-- La honda y Bloques ya son juegos web (reemplazan a los de la app).
select pg_temp.debe((select config -> 'web' ->> 'tienda' from public.games where id = 'honda') = 'piedra',
  'la honda web tiene la tienda de la piedra');
select pg_temp.debe((select config -> 'web' -> 'usa' ? 'assets/juegos/honda/goliat-ref.png' from public.games where id = 'honda'),
  'la honda web lista los dibujos que usa');
select pg_temp.debe((select config ? 'web' from public.games where id = 'bloques'),
  'Bloques es juego web');

-- Memoria, Rompecabezas, El laberinto y ¡Salta! ya son juegos web.
select pg_temp.debe((select count(*) from public.games where id in ('memoria', 'rompecabezas', 'laberinto', 'salta') and config ? 'web') = 4,
  'los cuatro juegos son web');
select pg_temp.debe((select value -> 'memoria' -> 'puntos' ->> 'pareja' from public.app_config where key = 'puntaje') = '20',
  'Memoria tiene sus puntos en el servidor');
select pg_temp.debe((select value -> 'rompecabezas' -> 'tope_min' ->> 'completo' from public.app_config where key = 'puntaje') = '6',
  'Rompecabezas tiene tope por minuto');

-- La pesca y el arca ya son para todos.
select pg_temp.debe((select count(*) from public.games where id in ('pesca_milagrosa', 'arca_noe') and not solo_probadores) = 2,
  'la pesca y el arca los ven todos');

-- Arriba, los dibujos de la app (no íconos dibujados aparte): todos los
-- juegos HTML llevan la estrella de Belén de los puntos y el corazón.
select pg_temp.debe((select bool_and(config -> 'web' -> 'usa' ? 'assets/juegos/objetos/estrella-belen.png'
                                     and config -> 'web' -> 'usa' ? 'assets/juegos/honda/premio-corazon.png')
                     from public.games where config ? 'web'),
  'los juegos HTML usan los íconos de la app');

-- Las portadas van relativas a assets/juegos/ (como todas).
select pg_temp.debe(not exists (select 1 from public.games where config -> 'web' ->> 'portada' like 'assets/%'),
  'ninguna portada web repite assets/juegos/');

-- La carga de la Aventura muestra la ovejita entera.
select pg_temp.debe((select config -> 'web' -> 'usa' ? 'assets/juegos/carrera/ovejita/saltar.png'
                     from public.games where id = 'viajera'), 'la Aventura carga con la ovejita entera');

-- Memoria muestra las cartas un segundo y medio al empezar.
select pg_temp.debe((select (config -> 'web' ->> 'vistazo_seg')::numeric from public.games where id = 'memoria') = 1.5,
  'memoria: vistazo de un segundo y medio al empezar');

-- Cada juego HTML explica sus estrellas en la entrada; la pesca es vertical
-- y tiene lombrices.
select pg_temp.debe(not exists (select 1 from public.games where config ? 'web'
    and jsonb_array_length(coalesce(config -> 'web' -> 'estrellas', '[]')) <> 3),
  'todos los juegos HTML explican sus 3 estrellas en filas');
select pg_temp.debe(not exists (select 1 from public.games where config ? 'web' and config -> 'web' ->> 'descripcion' like '%★%'),
  'la descripción ya no mete las estrellas en el párrafo');
select pg_temp.debe((select (config -> 'web' ->> 'horizontal')::boolean = false and (config -> 'web' ->> 'carnadas')::int = 5
                            and config -> 'web' -> 'usa' ? 'assets/juegos/mar/pesca/lombriz.png'
                     from public.games where id = 'pesca_milagrosa'), 'pesca vertical con 5 lombrices');
