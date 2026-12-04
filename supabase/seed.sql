-- Datos iniciales para un proyecto nuevo.

insert into public.app_config (key, value, description) values
  ('main_character',
   '"ovejita"',
   'Id del personaje principal. Debe existir en la tabla characters y en assets/characters/<id>.'),
  ('economy',
   '{"steps": "Pasos", "steps_long": "Pasos del Peregrino", "food": "Espigas", "coins": "Talentos",
     "levels": ["Semillita", "Oyente", "Caminante", "Aprendiz", "Explorador", "Sembrador", "Pescador", "Mensajero", "Discípulo", "Siervo fiel", "Siervo fiel de oro"]}',
   'Nombres de Pasos (experiencia), alimento, monedas y de cada nivel.'),
  ('features',
   '{"duels": false, "daily_challenge": true, "story_map": true, "videos": false}',
   'Encender o apagar secciones completas de la app.')
on conflict (key) do update set value = excluded.value, description = excluded.description;

insert into public.characters (id, name, enabled, is_selectable_as_main) values
  ('ovejita', 'Ovejita', true, true),
  ('ovejito', 'Ovejito', true, true)
on conflict (id) do nothing;

insert into public.games (id, name, enabled, age_groups, sort_order) values
  ('memoria',         'Memoria',          true,  '{kids_3_6,kids_7_11}',              10),
  ('rompecabezas',    'Rompecabezas',     true,  '{kids_3_6,kids_7_11}',              20),
  ('pesca_milagrosa', 'Pesca milagrosa',  false, '{kids_3_6,kids_7_11,teens_12_17}',  30),
  ('trivia',          'Trivia bíblica',   true,  '{kids_7_11,teens_12_17,adults}',    40)
on conflict (id) do nothing;
