-- Los tesoros ganados van en el perfil del jugador, aparte de las medallas.

insert into public.accessory_catalog
  (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, datos, enabled, sort)
values
  ('tesoro-prueba', 'Tesoro de Prueba', 'tesoro', 't.png', 10, 10, 0, 0, 1,
   3, '{"como": "Se gana en el mundo de Prueba."}'::jsonb, true, 1),
  ('tesoro-apagado', 'Tesoro apagado', 'tesoro', 'x.png', 10, 10, 0, 0, 1,
   4, '{}'::jsonb, false, 2),
  ('medalla-prueba', 'Medalla de Prueba', 'medalla', 'm.png', 10, 10, 0, 0, 1,
   3, '{}'::jsonb, true, 3);

-- Ana ganó un tesoro y una medalla; Caro no tiene nada.
insert into public.accessory_inventory (user_id, accessory_id, qty) values
  (:'ana', 'tesoro-prueba', 1),
  (:'ana', 'tesoro-apagado', 1),
  (:'ana', 'medalla-prueba', 1);

select pg_temp.como(:'caro');

select pg_temp.debe(
  (select jsonb_array_length(public.perfil_jugador(:'ana') -> 'tesoros')) = 1,
  'el perfil de Ana trae su tesoro');

select pg_temp.debe(
  (select public.perfil_jugador(:'ana') -> 'tesoros' -> 0 ->> 'id')
    = 'tesoro-prueba',
  'y trae el que ganó, con su id');

select pg_temp.debe(
  (select public.perfil_jugador(:'ana') -> 'tesoros' -> 0 -> 'datos' ->> 'como')
    like 'Se gana en%',
  'con el «cómo se gana», para poder explicarlo al tocarlo');

select pg_temp.debe(
  not exists (
    select 1 from jsonb_array_elements(
      public.perfil_jugador(:'ana') -> 'tesoros') t
    where t ->> 'id' in ('tesoro-apagado', 'medalla-prueba')),
  'ni los apagados ni las medallas entran en los tesoros');

select pg_temp.debe(
  (select jsonb_array_length(public.perfil_jugador(:'caro') -> 'tesoros')) = 0,
  'el que no ganó ninguno trae la lista vacía, no nulo');

select pg_temp.debe(
  (select bool_and(t ? k)
     from jsonb_array_elements(public.perfil_jugador(:'ana') -> 'tesoros') t,
          unnest(array['id','nombre','lugar','imagen','ancho','alto','x','y','w','zona','datos']) k),
  'trae los campos completos que pide Accessory.fromJson');
