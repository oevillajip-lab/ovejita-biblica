-- Un botón no puede quedarse pensando: cualquier consulta se corta a los 3
-- segundos (la app acepta entre 1,5 y 15). Las que corren por detrás y
-- pueden tardar más sin hacer esperar a nadie tienen su propio límite
-- (lentas: función → milisegundos).
update public.app_config
  set value = value || '{"limite_ms": 3000, "lentas": {"trivia_lote": 20000, "sync_offline": 15000, "delete-account": 20000}}'::jsonb
  where key = 'conexion';
