-- Biblia de estudio: marcas por partida, desmarcar quita, datos inválidos no.
select pg_temp.como(:'ana');
select pg_temp.debe((public.biblia_marcar('JHN', 3, 16, 'amarillo', true, 'Amor de Dios')->>'ok')::boolean, 'marca un versículo');
select pg_temp.debe((public.biblia_marcar('PSA', 23, 0, null, true, '')->>'ok')::boolean, 'marca un capítulo entero como favorito');
select pg_temp.debe(jsonb_array_length(public.biblia_marcas()) = 2, 'se ven las dos marcas');
select pg_temp.debe((public.biblia_marcar('JHN', 3, 16, 'verde', true, 'Amor de Dios')->>'ok')::boolean, 'cambia el color');
select pg_temp.debe((select count(*) from jsonb_array_elements(public.biblia_marcas()) x
                     where x->>'libro' = 'JHN' and x->>'color' = 'verde') = 1, 'una sola marca por versículo, con el color nuevo');

-- Otra partida (niños) no ve las de mayores.
select public.change_age_group(null, 'kids_7_11');
select pg_temp.debe(jsonb_array_length(public.biblia_marcas()) = 0, 'la partida de niños tiene sus propias marcas');
select public.change_age_group(null, 'adults');
select pg_temp.debe(jsonb_array_length(public.biblia_marcas()) = 2, 'al volver, las de mayores siguen');

-- Desmarcar todo quita la marca.
select pg_temp.debe((public.biblia_marcar('PSA', 23, 0, null, false, '')->>'quitada')::boolean, 'desmarcar la quita');
select pg_temp.debe(jsonb_array_length(public.biblia_marcas()) = 1, 'queda una');

-- Inválidos.
select pg_temp.debe(public.biblia_marcar('JHN', 300, 1, 'verde', false, '')->>'reason' = 'invalid', 'capítulo imposible');
select pg_temp.debe(public.biblia_marcar('JHN', 3, 1, 'Verde; drop', false, '')->>'reason' = 'invalid', 'color raro');

-- Nadie ve las marcas de otro.
select pg_temp.como(:'caro');
select pg_temp.debe(jsonb_array_length(public.biblia_marcas()) = 0, 'Caro no ve las de Ana');
