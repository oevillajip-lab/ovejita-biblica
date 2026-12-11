-- Cómo se arma la entrada de los juegos (la pantalla antes de jugar), desde
-- el servidor: fichas = cuáles y en qué orden ('nivel', 'lampara',
-- 'record'); en_fila = todas en una fila; letra = tamaño de la letra de las
-- fichas (10 a 22); espacio = aire antes del botón de jugar (0 a 48);
-- ranking_vertical = en los juegos acostados, el ranking se ve parado.
insert into public.app_config (key, value)
values ('entrada_juego', '{
  "_ayuda": "Entrada de los juegos (antes de jugar). fichas: cuáles se ven y en qué orden (nivel, lampara, record). en_fila: todas en una fila. letra: tamaño de la letra de las fichas (10 a 22). espacio: aire antes del botón de jugar (0 a 48). ranking_vertical: en los juegos acostados, el ranking se abre parado y al volver el juego sigue acostado.",
  "fichas": ["nivel", "lampara", "record"],
  "en_fila": true,
  "letra": 13,
  "espacio": 14,
  "ranking_vertical": true
}'::jsonb)
on conflict (key) do nothing;
