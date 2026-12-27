-- La mímica no va para los chicos: solo del lado de los grandes.
--
-- Es un juego de actuar y adivinar entre dos, y las escenas piden conocer
-- las historias. Un chico de 3 a 11 no la pasa bien ahí.
--
-- Quedan teens_12_17 y adults, que es el modo adultos de la app (de 12 para
-- arriba). Se saca de kids_3_6 y kids_7_11, así que en el modo niños no
-- aparece ni en minijuegos ni para desafiar.
--
-- Para volver a abrirla a los chicos alcanza con devolverle los dos grupos:
--   update public.games
--      set age_groups = '{kids_3_6,kids_7_11,teens_12_17,adults}'
--    where id = 'mimica';
-- El juego ya trae la parte hecha: con edad 0 o 1 reparte solo las escenas
-- «faciles» (juegos.json → mimica), que son las de una sola acción.

update public.games
   set age_groups = '{teens_12_17,adults}', updated_at = now()
 where id = 'mimica';
