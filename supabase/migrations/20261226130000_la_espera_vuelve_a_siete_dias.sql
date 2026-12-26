-- La espera entre cambios de rango vuelve a 7 días.
--
-- Ayer la bajé a 2 (48 horas) porque me lo pidieron así, sin darme cuenta de
-- que los 7 días ya estaban puestos desde antes y a propósito. Se vuelve al
-- valor original.
--
-- Y el aviso deja de tener el número escrito a mano: ahora lo saca de
-- app_config con {{economia.edad.dias_entre_cambios}}, como manda la regla de
-- textos con valores. Así, cambiar la espera es cambiar un número y el aviso
-- se acomoda solo, sin tocar el texto ni compilar.

update public.app_config
   set value = jsonb_set(value, '{edad,dias_entre_cambios}', '7'::jsonb)
 where key = 'economia';

update public.mensajes_servidor
   set texto = 'Cambiaste de edad hace poco. Vas a poder cambiar de nuevo dentro de {{economia.edad.dias_entre_cambios}} días.'
 where motivo = 'espera';
