-- Los envíos sin conexión de un jugador se atienden de a uno (no chocan si
-- la app manda lo mismo dos veces a la vez).
select pg_temp.debe(
  (select pg_get_functiondef('public.sync_offline(jsonb, jsonb)'::regprocedure)
     like '%pg_advisory_xact_lock%'),
  'sync_offline espera su turno por jugador');
