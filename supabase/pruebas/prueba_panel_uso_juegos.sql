-- Panel: el informe de uso de los juegos.
--
-- Lo que importa: que solo lo vea un admin, que cuente bien las partidas
-- terminadas (las de sin conexión incluidas, que llegan tarde) y que no cuente
-- las que quedaron sin terminar.
reset role;

-- Partidas de prueba: Ana jugó 3 a la sopa (una de ellas vieja, como si
-- hubiera llegado al volver la señal) y 1 al laberinto. Caro, 1 a la sopa.
-- Y una sin terminar, que no tiene que contar.
insert into public.plays (user_id, slot, kind, game, started_at, finished_at)
values (:'ana', 'adultos', 'minijuego', 'sopa', now() - interval '2 hours', now() - interval '2 hours'),
       (:'ana', 'adultos', 'minijuego', 'sopa', now() - interval '1 hours', now() - interval '1 hours'),
       (:'ana', 'adultos', 'minijuego', 'sopa', now() - interval '3 days', now() - interval '10 minutes'),
       (:'ana', 'adultos', 'minijuego', 'laberinto', now() - interval '1 hours', now() - interval '1 hours'),
       (:'caro', 'adultos', 'minijuego', 'sopa', now() - interval '1 hours', now() - interval '1 hours'),
       (:'ana', 'adultos', 'minijuego', 'sopa', now() - interval '5 minutes', null);

-- Un jugador cualquiera no ve nada.
select pg_temp.como(:'ana');
select pg_temp.debe(public.panel_uso_juegos(30) = '{}'::jsonb,
  'un jugador normal no ve el informe del panel');
reset role;

-- De acá en más, como admin. Los admin salen de app_config.admins, por correo.
update public.app_config set value = value || '["ana@x"]'::jsonb where key = 'admins';
select pg_temp.como(:'ana');

create temp table informe as select public.panel_uso_juegos(30) v;
grant all on informe to public;

select pg_temp.debe((select v from informe) ? 'juegos' and (select v from informe) ? 'activos',
  'el informe trae los juegos y los jugadores activos');

-- La sopa: 4 partidas terminadas (incluida la vieja que llegó tarde), 2
-- jugadores. La que quedó sin terminar no cuenta.
select pg_temp.debe((select (j ->> 'partidas')::int
                       from informe, jsonb_array_elements(v -> 'juegos') j
                      where j ->> 'id' = 'sopa') = 4,
  'cuenta las 4 partidas terminadas de la sopa y no la que quedó a medias');
select pg_temp.debe((select (j ->> 'jugadores_periodo')::int
                       from informe, jsonb_array_elements(v -> 'juegos') j
                      where j ->> 'id' = 'sopa') = 2,
  'y cuenta los dos jugadores distintos');

-- Una partida empezada hace tres días pero terminada recién (llegó al volver
-- la señal) entra igual en el período: lo que vale es cuándo se dio por buena.
select pg_temp.debe((select (j ->> 'partidas_periodo')::int
                       from informe, jsonb_array_elements(v -> 'juegos') j
                      where j ->> 'id' = 'sopa') = 4,
  'una partida de sin conexión que llegó tarde cuenta igual');

-- Un juego que nadie tocó sale con cero, no desaparece: justamente es lo que
-- hay que ver.
select pg_temp.debe(exists (
    select 1 from informe, jsonb_array_elements(v -> 'juegos') j
     where j ->> 'id' = 'memoria' and (j ->> 'partidas')::int = 0),
  'un juego que nadie jugó sale en la lista con cero');

-- El más jugado va primero.
select pg_temp.debe((select v -> 'juegos' -> 0 ->> 'id' from informe) = 'sopa',
  'el más jugado del período va primero');

-- Los desbloqueos se cuentan, para ver quién ya pagó un juego.
insert into public.juegos_desbloqueados (user_id, slot, juego) values (:'caro', 'adultos', 'sopa')
  on conflict do nothing;
select pg_temp.debe((select (j ->> 'abierto_por')::int
                       from informe, jsonb_array_elements(public.panel_uso_juegos(30) -> 'juegos') j
                      where j ->> 'id' = 'sopa') = 1,
  'muestra cuántos jugadores tienen el juego abierto');

-- Y un desbloqueo repetido no suma: la clave es (jugador, perfil, juego), así
-- que un toque doble o una partida reenviada no cobran dos veces.
select pg_temp.debe((select count(*) from public.juegos_desbloqueados
                      where user_id = :'caro' and slot = 'adultos' and juego = 'sopa') = 1,
  'un desbloqueo repetido no agrega otra fila');

-- Los jugadores activos salen ordenados por partidas.
select pg_temp.debe((select v -> 'activos' -> 0 ->> 'partidas' from informe)::int >= 4,
  'el jugador más activo va primero, con sus partidas');

-- Pedir días disparatados no rompe nada.
select pg_temp.debe((select (public.panel_uso_juegos(-5) ->> 'dias')::int) = 1
                    and (select (public.panel_uso_juegos(99999) ->> 'dias')::int) = 365,
  'un período disparatado se acomoda en vez de fallar');

-- ---------------------------------------------------------------------
-- Trivia y la ruleta se guardan distinto: con kind y sin game. El panel las
-- contaba en cero por cruzar solo por game, y es lo segundo más jugado.
-- ---------------------------------------------------------------------
reset role;
insert into public.plays (user_id, slot, kind, game, started_at, finished_at)
values (:'ana', 'adultos', 'trivia', null, now() - interval '2 hours', now() - interval '2 hours'),
       (:'ana', 'adultos', 'trivia', null, now() - interval '1 hours', now() - interval '1 hours'),
       (:'caro', 'adultos', 'girar', null, now() - interval '1 hours', now() - interval '1 hours'),
       (:'ana', 'adultos', 'parada', null, now() - interval '1 hours', now() - interval '1 hours');
select pg_temp.como(:'ana');

select pg_temp.debe((select (j ->> 'partidas')::int
                       from jsonb_array_elements(public.panel_uso_juegos(30) -> 'juegos') j
                      where j ->> 'id' = 'trivia') = 2,
  'las partidas de trivia se cuentan, aunque vayan sin el campo game');
select pg_temp.debe((select (j ->> 'partidas')::int
                       from jsonb_array_elements(public.panel_uso_juegos(30) -> 'juegos') j
                      where j ->> 'id' = 'girar') = 1,
  'y las de la ruleta también, que ni siquiera tiene fila en games');
select pg_temp.debe((select j ->> 'nombre'
                       from jsonb_array_elements(public.panel_uso_juegos(30) -> 'juegos') j
                      where j ->> 'id' = 'girar') = '¡A girar!',
  'y sale con su nombre, no con el código suelto');
select pg_temp.debe((select (j ->> 'fuera_de_la_tabla')::boolean
                       from jsonb_array_elements(public.panel_uso_juegos(30) -> 'juegos') j
                      where j ->> 'id' = 'parada'),
  'las paradas salen marcadas como algo que no es un juego de la tabla');
select pg_temp.debe((select (j ->> 'fuera_de_la_tabla')::boolean
                       from jsonb_array_elements(public.panel_uso_juegos(30) -> 'juegos') j
                      where j ->> 'id' = 'sopa') is false,
  'y un juego de la tabla no sale marcado así');
reset role;
