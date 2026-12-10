-- Lo que solo funciona con buena conexión (competencia y jugar con otros):
-- sin red o con señal mala, esos botones se ven apagados y no dejan entrar.
-- Se cambia acá, sin compilar.
update public.app_config
  set value = value || '{"solo_en_linea": ["liga", "ligas", "desafios", "ranking", "ranking_rebanos", "rebano", "amigos"]}'::jsonb
  where key = 'conexion' and not (value ? 'solo_en_linea');
