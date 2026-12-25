-- La rueda quedó demasiado servicial: probándola se notaba que caía justo lo
-- que faltaba y la partida terminaba muy rápido. Con empuje 1,7 la última
-- categoría caía el 67 % de las veces (giro y medio).
--
-- Baja a 1,3: la última cae el 42 % (dos giros y medio), contra el 20 % y
-- cinco giros de antes. Sigue ayudando de verdad al final, pero más de la
-- mitad de las veces te da otra, así que no se siente dirigida.
--
-- Al principio queda casi igual que pareja (21 % contra 20 % con una
-- ganada), que era la idea: que el cambio no se note hasta el final.

update public.app_config
   set value = jsonb_set(value, '{ruleta,empuje}', '1.3'::jsonb, true)
 where key = 'desafios';
