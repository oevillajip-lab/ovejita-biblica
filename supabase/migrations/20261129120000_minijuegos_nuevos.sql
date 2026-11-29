-- Minijuegos nuevos en el inicio (se pueden apagar con enabled = false).
insert into public.games (id, name, enabled, age_groups, sort_order) values
  ('bloques',       'Bloques del templo', true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 50),
  ('honda',         'La honda de David',  true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 60),
  ('zorritos',      'Toca rápido',        true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 70),
  ('oveja_perdida', 'La oveja perdida',   true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 80)
on conflict (id) do update set enabled = true, name = excluded.name, age_groups = excluded.age_groups, sort_order = excluded.sort_order;
