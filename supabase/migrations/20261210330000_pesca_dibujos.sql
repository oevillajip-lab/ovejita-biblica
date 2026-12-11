-- La pesca milagrosa usa la cabeza de la mascota de la app (se copia junto
-- al juego) y lleva la etiqueta «¡Nuevo!» hasta fin de mes.
update public.games
  set config = jsonb_set(
    jsonb_set(config, '{web,usa}',
              '["assets/juegos/lado/ovejita-cabeza.png", "assets/juegos/lado/carnerito-cabeza.png"]'::jsonb),
    '{nuevo_hasta}', '"2026-12-31"'::jsonb)
  where id = 'pesca_milagrosa' and config ? 'web';
