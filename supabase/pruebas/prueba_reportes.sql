-- Reportar un problema: límites, y que solo el administrador los vea y los
-- pueda contestar.

update public.app_config
   set value = jsonb_build_object('largo_maximo', 60, 'largo_minimo', 10,
                                  'por_dia', 2, 'correo', 'x@x')
 where key = 'soporte';
update public.app_config set value = '["ana@x"]'::jsonb where key = 'admins';

select pg_temp.debe(public._es_admin(:'ana'), 'Ana es administradora');
select pg_temp.debe(not public._es_admin(:'beto'), 'Beto no');

-- ---------------------------------------------------------------------------
select pg_temp.como(:'beto');

select pg_temp.debe(
  (public.reportar_problema('corto') ->> 'reason') = 'muy_corto',
  'un texto de dos palabras no pasa');
select pg_temp.debe(
  (public.reportar_problema(repeat('a', 200)) ->> 'reason') = 'muy_largo',
  'un texto larguísimo tampoco');

-- Los espacios de más no sirven para disimular un texto largo.
select pg_temp.debe(
  (public.reportar_problema('hola amigo' || repeat('   ', 60) || 'chau')
     ->> 'ok')::boolean,
  'los espacios de más se achican y el texto entra');

select pg_temp.debe(
  (select texto from public.reportes order by id desc limit 1) = 'hola amigo chau',
  'y se guarda ya limpio');

-- Los caracteres de control se sacan; el texto en sí se guarda tal cual,
-- porque quien lo muestra es el que tiene que tratarlo como texto.
select pg_temp.debe(
  -- El byte nulo no puede existir en un texto de Postgres, así que no hay
  -- forma de que llegue: se prueban los demás caracteres de control.
  (public.reportar_problema(E'se me\x07cayo el\x1F telefono') ->> 'ok')::boolean,
  'un texto con caracteres raros entra, ya limpio');
select pg_temp.debe(
  (select texto from public.reportes order by id desc limit 1)
    = 'se me cayo el telefono',
  'y quedan afuera los caracteres de control');

-- El tercero del día ya no entra.
select pg_temp.debe(
  (public.reportar_problema('este es el tercero de hoy y no debería entrar')
     ->> 'reason') = 'muchos_hoy',
  'más de los permitidos por día no entra');

-- ---------------------------------------------------------------------------
-- Beto ve los suyos, pero no puede usar el panel.
select pg_temp.debe(
  (select count(*) from public.reportes) = 2,
  've sus propios reportes');
select pg_temp.debe(
  jsonb_array_length(public.reportes_ver()) = 0,
  'pero el panel no le muestra nada');
select pg_temp.debe(
  (public.reporte_responder(
     (select min(id) from public.reportes), 'ya lo vemos') ->> 'reason')
   = 'no_autorizado',
  'y no puede contestar reportes');

-- ---------------------------------------------------------------------------
-- La administradora sí.
select pg_temp.como(:'ana');
select pg_temp.debe(
  jsonb_array_length(public.reportes_ver()) = 2,
  'el panel le muestra los reportes');
select pg_temp.debe(
  (public.reportes_ver() -> 0 ->> 'nombre') is not null,
  'con el nombre de quien lo mandó');

create temp table resp as select public.reporte_responder(
  (select min(id) from public.reportes), 'Lo estamos viendo, gracias.') r;

select pg_temp.debe(((select r from resp) ->> 'ok')::boolean,
  'puede contestar');
select pg_temp.debe(
  (select estado from public.reportes order by id limit 1) = 'respondido',
  'y el reporte queda respondido');

-- La respuesta le llega al jugador como aviso del juego.
select pg_temp.debe(
  exists (select 1 from public.avisos
           where user_id = :'beto' and tipo = 'soporte'
             and cuerpo = 'Lo estamos viendo, gracias.'),
  'la respuesta le llega como aviso');

-- Filtrar por estado.
select pg_temp.debe(
  jsonb_array_length(public.reportes_ver('respondido')) = 1,
  'se pueden filtrar por estado');

-- Un estado inventado no se acepta.
select pg_temp.debe(
  (public.reporte_estado((select min(id) from public.reportes), 'cualquiera')
     ->> 'reason') = 'estado_raro',
  'un estado inventado no entra');

-- Sin sesión no se reporta nada.
select pg_temp.como('');
select pg_temp.debe(
  (public.reportar_problema('un texto perfectamente válido acá')
     ->> 'reason') = 'sin_sesion',
  'sin sesión no se puede reportar');

-- ---------------------------------------------------------------------------
-- La búsqueda del panel y las sanciones a mano.
select pg_temp.como(:'beto');
select pg_temp.debe(
  jsonb_array_length(public.panel_jugadores()) = 0,
  'el que no es administrador no busca jugadores en el panel');
select pg_temp.debe(
  (public.panel_sancionar(:'caro', 2, 'prueba') ->> 'reason') = 'no_autorizado',
  'ni puede sancionar');

select pg_temp.como(:'ana');
select pg_temp.debe(
  jsonb_array_length(public.panel_jugadores()) >= 4,
  'la administradora ve a todos, de cualquier edad');
select pg_temp.debe(
  jsonb_array_length(public.panel_jugadores('Beto')) = 1,
  'y puede buscar por nombre');
select pg_temp.debe(
  (public.panel_jugadores('Beto') -> 0 ->> 'codigo') is not null,
  'con su código a la vista');

select pg_temp.debe(
  (public.panel_sancionar(:'ana', 2) ->> 'reason') = 'es_uno_mismo',
  'no se puede sancionar a sí misma');
select pg_temp.debe(
  (public.panel_sancionar(:'beto', 9) ->> 'reason') = 'nivel_raro',
  'un nivel inventado no entra');

select pg_temp.debe(
  (public.panel_sancionar(:'beto', 3, 'por hacer trampa') ->> 'ok')::boolean,
  'puede sancionar');
select pg_temp.debe(
  (select nivel from public.sanciones where user_id = :'beto') = 3,
  'la sanción queda puesta');
select pg_temp.debe(
  exists (select 1 from public.avisos where user_id = :'beto' and tipo = 'sancion'),
  'y al jugador le llega el aviso');
select pg_temp.debe(
  (public.panel_jugadores('Beto') -> 0 -> 'sancion' ->> 'nivel') = '3',
  'la búsqueda del panel la muestra');

select pg_temp.debe(
  (public.panel_sancionar(:'beto', 0) ->> 'ok')::boolean,
  'y se puede levantar');
select pg_temp.debe(
  not exists (select 1 from public.sanciones where user_id = :'beto'),
  'con lo que la sanción desaparece');
