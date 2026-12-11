-- La gran aventura (reemplaza a la viajera, mismo juego en el servidor):
-- también suman la bandera, el maná y la estrella.
update public.app_config
  set value = jsonb_set(
    jsonb_set(value, '{viajera,puntos}',
              (value #> '{viajera,puntos}') || '{"bandera": 50, "mana": 20, "estrella": 30}'::jsonb),
    '{viajera,tope_min}',
    (value #> '{viajera,tope_min}') || '{"bandera": 6, "estrella": 12}'::jsonb)
  where key = 'puntaje' and value ? 'viajera' and not (value #> '{viajera,puntos}' ? 'bandera');
