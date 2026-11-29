-- La corredora sale; entra "Arma la figura" (rompecabezas en movimiento).
update public.games set enabled = false where id = 'corredora';
insert into public.games (id, name, enabled, age_groups, sort_order) values
  ('figura', 'Arma la figura', true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 32)
on conflict (id) do update set enabled = true, name = excluded.name, sort_order = excluded.sort_order;
