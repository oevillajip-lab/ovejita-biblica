-- Siempre 2 mundos por delante del que se juega, listos para jugar sin
-- internet (con sus preguntas y personajes).
select pg_temp.debe((select (value ->> 'mundos_adelante')::int from public.app_config
                     where key = 'trivia_offline') = 2,
  'se guardan los 2 mundos que siguen al actual');
