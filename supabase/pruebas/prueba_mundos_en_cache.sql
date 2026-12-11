-- Siempre 2 mundos para jugar sin internet: el actual y el siguiente.
select pg_temp.debe((select (value ->> 'mundos_adelante')::int from public.app_config
                     where key = 'trivia_offline') = 1,
  'se guardan el mundo actual y uno por delante');
