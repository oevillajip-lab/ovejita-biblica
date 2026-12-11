-- La pesca ahora es con caña: la descripción de la entrada lo dice.
update public.games
   set config = jsonb_set(config, '{web,descripcion}',
     '"Baja el anzuelo y pesca un pez por vez. ¡Donde brilla la luz nada el pez dorado!"'::jsonb)
 where id = 'pesca_milagrosa';
