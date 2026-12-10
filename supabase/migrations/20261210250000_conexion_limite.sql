-- Lo máximo que la app espera cualquier consulta al servidor antes de darla
-- por fallida (si se corta la señal en medio del juego, nada queda pensando
-- para siempre). La app lo acepta entre 3 y 60 segundos.
update public.app_config
  set value = value || '{"limite_ms": 10000}'::jsonb
  where key = 'conexion' and not (value ? 'limite_ms');
