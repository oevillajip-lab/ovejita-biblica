-- El rompecabezas está apagado y no aparece en ningún lado.
--
-- No alcanza con sacarlo de la lista de minijuegos: un juego apagado que
-- igual se puede desafiar es el mismo error que ya pasó con el candado
-- (bloqueado en minijuegos, libre en desafíos). Se comprueba de los dos lados,
-- y que prenderlo de vuelta sea un solo cambio.
reset role;

select pg_temp.debe(not (select enabled from public.games where id = 'rompecabezas'),
  'el rompecabezas está apagado');

select pg_temp.debe(not ('rompecabezas' = any (public._desafio_juegos())),
  'apagado, no aparece en la lista de desafíos');

select pg_temp.debe(not public._desafio_juego_ok('rompecabezas'),
  'apagado, desafio_crear no lo acepta');

-- Prenderlo tiene que ser un solo cambio: la fila sigue ahí con su
-- configuración, así no hay que rearmar nada el día que vuelva.
select pg_temp.debe(exists (select 1 from public.games
                            where id = 'rompecabezas' and config ? 'web'),
  'lo apagaron, no lo borraron: conserva su configuración');

update public.games set enabled = true where id = 'rompecabezas';
select pg_temp.debe('rompecabezas' = any (public._desafio_juegos()),
  'con solo prenderlo vuelve a los desafíos');
update public.games set enabled = false where id = 'rompecabezas';
