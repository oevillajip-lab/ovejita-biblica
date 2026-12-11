-- La entrada de los juegos se arma desde el servidor.
select pg_temp.debe(exists (select 1 from public.app_config where key = 'entrada_juego'),
  'la entrada de los juegos tiene su configuración');
select pg_temp.debe((select value -> 'fichas' ? 'nivel' from public.app_config where key = 'entrada_juego'),
  'la entrada muestra el nivel');
select pg_temp.debe((select (value ->> 'letra')::numeric between 10 and 22 from public.app_config where key = 'entrada_juego'),
  'la letra de las fichas está dentro de lo que acepta la app');
