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
