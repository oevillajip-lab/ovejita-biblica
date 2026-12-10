-- La app lee cómo manejar la señal desde app_config.
select pg_temp.debe((select (value ->> 'espera_ms')::int from public.app_config where key = 'conexion') between 1000 and 15000,
  'espera_ms dentro del rango que acepta la app');
select pg_temp.debe((select (value ->> 'reintento_min')::numeric from public.app_config where key = 'conexion') > 0,
  'reintento_min positivo');
select pg_temp.debe((select value -> 'solo_en_linea' ? 'liga' from public.app_config where key = 'conexion'),
  'la liga está en lo que necesita conexión');
select pg_temp.debe((select (value ->> 'limite_ms')::int from public.app_config where key = 'conexion') between 3000 and 60000,
  'limite_ms dentro del rango que acepta la app');
