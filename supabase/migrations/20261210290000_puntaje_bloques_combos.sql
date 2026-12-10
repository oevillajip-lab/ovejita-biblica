-- Bloques como el Tetris: borrar varias filas de una vez vale más (doble,
-- triple, tetris), además de lo que vale cada fila.
update public.app_config
  set value = jsonb_set(
    jsonb_set(value, '{bloques,puntos}',
              (value #> '{bloques,puntos}') || '{"doble": 100, "triple": 300, "tetris": 800}'::jsonb),
    '{bloques,tope_min}',
    (value #> '{bloques,tope_min}') || '{"doble": 20, "triple": 12, "tetris": 10}'::jsonb)
  where key = 'puntaje' and value ? 'bloques' and not (value #> '{bloques,puntos}' ? 'tetris');
