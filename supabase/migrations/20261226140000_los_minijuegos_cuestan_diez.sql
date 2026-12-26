-- Los minijuegos pasan a costar 10 talentos, siempre el mismo precio.
--
-- Antes era una escalera: 5 el primero, 8 el segundo, 10, 12, 15, 18 y 20 de
-- ahí en adelante. Ahora son 10 fijos, el primero y el décimo igual.
--
-- La lista de precios funciona así: el primero, el segundo… y el último se
-- repite para todos los que siguen. Con un solo valor, ese valor vale siempre.
--
-- Al que YA desbloqueó un juego no se le cobra nada: el desbloqueo es una fila
-- en juegos_desbloqueados y desbloquear_juego comprueba primero si ya lo tiene
-- y devuelve «ya» sin tocar los talentos. Nadie paga dos veces ni se le quita
-- lo que compró más caro.
--
-- Trivia y ¡A girar! no entran en esto: son libres desde la instalación
-- (están en la lista de iniciales desde 20261225300000) y ni siquiera cuentan
-- para el precio, porque _precio_desbloqueo saltea los juegos iniciales.

update public.app_config
   set value = jsonb_set(
         jsonb_set(value, '{precios}', '[10]'::jsonb),
         '{_ayuda}',
         to_jsonb('Juegos con candado. iniciales: abiertos desde el principio (trivia y girar van siempre acá). precios: lista; el primero, el segundo… y el último se repite. Con un solo valor, todos cuestan lo mismo. partidas_min: partidas jugadas antes de poder desbloquear. regalo_bienvenida: talentos para los jugadores nuevos.'::text))
 where key = 'desbloqueos';
