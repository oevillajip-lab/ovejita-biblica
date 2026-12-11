-- La velocidad de los juegos HTML se guarda con los datos de la partida.
select pg_temp.debe((select value -> 'claves' ? 'fps' and value -> 'claves' ? 'fps_bajo' and value -> 'claves' ? 'webgl'
                     from public.app_config where key = 'partida_datos'),
  'los datos de la partida guardan la velocidad del juego');
select pg_temp.debe((select value -> 'claves' ? 'errores' from public.app_config where key = 'partida_datos'),
  'las claves de antes siguen');
