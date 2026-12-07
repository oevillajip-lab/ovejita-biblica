-- Las medallas del jugador van en su perfil: se ganan, no se visten, y las
-- ve quien entre a verlo.

-- Una medalla y un gorro en el catálogo, para no depender del contenido real.
insert into public.accessory_catalog
  (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, datos, enabled, sort)
values
  ('medalla-prueba', 'Medalla de Prueba', 'medalla', 'm.png', 10, 10, 0, 0, 1,
   3, '{"como": "Se gana completando el mundo de Prueba."}'::jsonb, true, 1),
  ('medalla-apagada', 'Medalla apagada', 'medalla', 'x.png', 10, 10, 0, 0, 1,
   4, '{}'::jsonb, false, 2),
  ('gorro-prueba', 'Gorro de Prueba', 'cabeza', 'g.png', 10, 10, 0, 0, 1,
   1, '{}'::jsonb, true, 3);

-- Ana ganó la medalla; Caro no tiene ninguna.
insert into public.accessory_inventory (user_id, accessory_id, qty) values
  (:'ana', 'medalla-prueba', 1),
  (:'ana', 'medalla-apagada', 1),
  (:'ana', 'gorro-prueba', 1);

select pg_temp.como(:'caro');

select pg_temp.debe(
  (select jsonb_array_length(public.perfil_jugador(:'ana') -> 'medallas')) = 1,
  'el perfil de Ana trae su medalla');

select pg_temp.debe(
  (select public.perfil_jugador(:'ana') -> 'medallas' -> 0 ->> 'id')
    = 'medalla-prueba',
  'y trae la que ganó, con su id');

select pg_temp.debe(
  (select public.perfil_jugador(:'ana') -> 'medallas' -> 0 -> 'datos' ->> 'como')
    like 'Se gana completando%',
  'con el «cómo se gana», para poder explicarlo al tocarla');

select pg_temp.debe(
  not exists (
    select 1 from jsonb_array_elements(
      public.perfil_jugador(:'ana') -> 'medallas') m
    where m ->> 'id' = 'medalla-apagada'),
  'una medalla apagada en el catálogo no se muestra');

select pg_temp.debe(
  not exists (
    select 1 from jsonb_array_elements(
      public.perfil_jugador(:'ana') -> 'medallas') m
    where m ->> 'id' = 'gorro-prueba'),
  'lo que no es medalla no entra en las medallas');

select pg_temp.debe(
  (select jsonb_array_length(public.perfil_jugador(:'caro') -> 'medallas')) = 0,
  'el que no ganó ninguna trae la lista vacía, no nulo');

-- Una medalla no se viste: no aparece en lo que lleva puesto.
select pg_temp.debe(
  (select public.perfil_jugador(:'ana') -> 'accesorios') = '{}'::jsonb,
  'la medalla no se cuela en lo que lleva puesto');

-- Sigue andando lo de antes.
select pg_temp.debe(
  (select public.perfil_jugador(:'ana') ->> 'nombre') = 'Ana',
  'el perfil sigue trayendo el nombre');
select pg_temp.debe(
  (select public.perfil_jugador(:'ana') ->> 'es_yo') = 'false',
  'el perfil de otro no dice que es mío');

-- La app arma los accesorios con Accessory.fromJson, que pide estos campos
-- sin nulos: si falta uno, revienta al abrir el perfil.
select pg_temp.debe(
  (select bool_and(m ? k)
     from jsonb_array_elements(public.perfil_jugador(:'ana') -> 'medallas') m,
          unnest(array['id','nombre','lugar','imagen','ancho','alto',
                       'x','y','w','zona','datos']) k),
  'cada medalla trae todos los campos que la app necesita');
