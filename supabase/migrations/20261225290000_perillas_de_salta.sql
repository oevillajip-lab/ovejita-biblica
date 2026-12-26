-- ¡Salta!: todos sus números, editables desde el servidor.
--
-- Antes estaban escritos dentro del juego. Ahora el juego los lee de
-- games.config.web.salta y lo que falte usa el de siempre, así que esto no
-- cambia nada del juego: deja los mismos valores, pero a la vista y editables
-- sin compilar ni rearmar el HTML.
--
-- Para probar algo en caliente alcanza con un update a esta misma clave. Por
-- ejemplo, un monte más corto y más corazones para los que recién empiezan:
--   update public.games
--      set config = jsonb_set(config, '{web,salta,alto_base}', '3'::jsonb)
--    where id = 'salta';
--
-- Ojo con dos: «salto» y «ancho_por_segundo» no mueven a la ovejita, son lo
-- que el juego SUPONE que alcanza para colocar las nubes. Si se suben, las
-- nubes quedan más separadas y el monte se vuelve más difícil, no más fácil.

update public.games
   set config = jsonb_set(config, '{web,salta}', jsonb_build_object(
     -- El monte
     'alto_base', 5,                    -- alto en pantallas, antes del nivel
     'alto_por_nivel', 1,               -- cuánto más alto por cada nivel
     'corazones', 3,                    -- vidas de la partida
     -- Separación entre nubes (si se agranda, hay que saltar más lejos)
     'paso_minimo', 0.14,
     'hueco_base', 0.05,
     'hueco_por_nivel', 0.004,
     'hueco_tope', 0.1,
     -- Qué sale: resorte, nube o piedra (lo que no es resorte ni nube)
     'prob_resorte', 0.08,
     'prob_nube', 0.55,
     -- Nubes grises, las que se deshacen al pisarlas (son de regalo)
     'grises_base', 0.06,
     'grises_por_nivel', 0.02,
     'grises_tope', 0.3,
     -- Nubes que se mueven de costado
     'nubes_que_se_mueven_desde', 3,    -- desde qué nivel aparecen
     'prob_que_se_mueva', 0.35,
     'cuanto_se_mueve', 0.12,
     -- El rebote
     'impulso_nube', 1.3,
     'impulso_resorte', 2.2,
     -- Piedras que caen del monte
     'rocas_desde_nivel', 2,
     'roca_cada', 4.5,                  -- segundos entre piedras (nivel 1)
     'roca_cada_min', 1.6,              -- nunca más seguido que esto
     'roca_cada_max', 5,                -- ni más espaciado que esto
     'roca_velocidad', 0.55,            -- pantallas por segundo que baja
     -- Lo que se junta en el camino
     'prob_premio', 0.35,
     'prob_talento', 0.12,              -- de esos premios, cuáles son talento
     -- Cuánto se endurece por nivel (la parte por edad queda en el juego)
     'dificultad_por_nivel', 0.045,
     'dificultad_tope_nivel', 24,
     -- Lo que el juego supone que alcanza un salto, para colocar las nubes
     'salto', 0.325,
     'ancho_por_segundo', 0.8))
 where id = 'salta' and config ? 'web';
