-- La entrada muestra cómo se gana cada estrella en filas (★★★, ★★, ★) con
-- una frase corta al lado: config.web.estrellas = [3, 2, 1]. La descripción
-- queda en una sola idea, sin las estrellas metidas en el párrafo.
create temporary table _entradas (id text, descripcion text, tres text, dos text, una text) on commit drop;
insert into _entradas values
  ('memoria', 'Da vuelta las cartas y encuentra las parejas.', 'Pocos intentos', 'Todas las parejas', 'Un tercio'),
  ('rompecabezas', 'Cambia las piezas de lugar y arma la imagen.', 'Pocos cambios', 'Armado a tiempo', 'Casi la mitad'),
  ('honda', 'Derriba a Goliat con tu honda.', 'Vence a los 3', 'Vence a 2', 'Vence a 1'),
  ('bloques', 'Acomoda las piedras y levanta el muro.', 'Llega a la meta', 'Más de la mitad', 'Un cuarto'),
  ('arca_noe', 'Junta cada animal con su pareja.', '¡Sobran movimientos!', 'Sobran algunos', 'Justo a tiempo'),
  ('laberinto', 'Sal de Egipto antes de que se cierre.', 'Sin perder corazones', 'Pierde solo uno', 'Llega a la salida'),
  ('salta', 'Sube de nube en nube hasta la cima.', 'Sin perder corazones', 'Llega a la cima', 'Pasa la mitad'),
  ('pesca_milagrosa', 'Llena la barca: abajo nadan los peces grandes.', '¡Muy rápido!', '¡Debes apresurarte!', 'Muy relajado'),
  ('viajera', 'Salta de mundo en mundo hasta la meta.', 'Sin perder corazones', 'Llega a la meta', 'Pasa la bandera');

update public.games g
set config = jsonb_set(
  jsonb_set(g.config, '{web,descripcion}', to_jsonb(e.descripcion)),
  '{web,estrellas}', jsonb_build_array(e.tres, e.dos, e.una))
from _entradas e
where g.id = e.id and g.config ? 'web';
