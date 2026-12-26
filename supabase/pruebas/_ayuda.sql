-- Ayudas para las pruebas (se cargan antes de cada prueba_*.sql).
\set QUIET on
\pset tuples_only on

-- Actuar como un jugador (lo que hace el token de Supabase).
create function pg_temp.como(u text) returns void language sql as
$$ select set_config('request.jwt.claim.sub', u, false) $$;

-- Si la condición no se cumple, la prueba falla con el mensaje.
create function pg_temp.debe(ok boolean, que text) returns void language plpgsql as
$$ begin
  if ok is distinct from true then
    raise exception 'FALLA: %', que;
  end if;
end $$;

-- Jugadores de prueba.
\set ana '00000000-0000-0000-0000-00000000000a'
\set beto '00000000-0000-0000-0000-00000000000b'
\set caro '00000000-0000-0000-0000-00000000000c'
\set dani '00000000-0000-0000-0000-00000000000d'

-- Abre un juego para TODOS los jugadores de prueba que existan en ese momento.
-- Se usa en las pruebas que no son sobre el candado y solo necesitan poder
-- jugar o desafiar (el candado tiene su propia prueba).
create or replace function pg_temp.abrir(p_juego text) returns void
language sql as $$
  insert into public.juegos_desbloqueados (user_id, slot, juego)
  select p.user_id, s.slot, p_juego
    from public.profiles p, (values ('adultos'), ('ninos')) as s(slot)
  on conflict do nothing;
$$;

-- Lo mismo para todos los juegos encendidos de una vez.
create or replace function pg_temp.abrir_todos() returns void
language sql as $$
  insert into public.juegos_desbloqueados (user_id, slot, juego)
  select p.user_id, s.slot, g.id
    from public.profiles p, public.games g,
         (values ('adultos'), ('ninos')) as s(slot)
   where g.enabled
  on conflict do nothing;
$$;
