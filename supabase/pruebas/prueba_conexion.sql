-- La app lee cómo manejar la señal desde app_config.
select pg_temp.debe((select (value ->> 'espera_ms')::int from public.app_config where key = 'conexion') between 1000 and 15000,
  'espera_ms dentro del rango que acepta la app');
select pg_temp.debe((select (value ->> 'reintento_min')::numeric from public.app_config where key = 'conexion') > 0,
  'reintento_min positivo');
select pg_temp.debe((select value -> 'solo_en_linea' ? 'liga' from public.app_config where key = 'conexion'),
  'la liga está en lo que necesita conexión');
select pg_temp.debe((select (value ->> 'limite_ms')::int from public.app_config where key = 'conexion') between 3000 and 6000,
  'un botón espera lo justo: ni tan poco que corte una conexión lenta, ni más de 6 segundos');
select pg_temp.debe((select (value #>> '{lentas,trivia_lote}')::int from public.app_config where key = 'conexion') > 3000,
  'el lote de preguntas (de fondo) puede tardar más');
select pg_temp.debe((select (value ->> 'espera_ms')::int from public.app_config where key = 'conexion')
                    > (select (value ->> 'limite_ms')::int from public.app_config where key = 'conexion'),
  'antes de pasar a sin conexión se espera más que lo que espera un botón (cortes cortos de señal)');
select pg_temp.debe((select (value ->> 'reintento_min')::numeric from public.app_config where key = 'conexion') <= 2,
  'sin conexión, se vuelve a probar seguido');
