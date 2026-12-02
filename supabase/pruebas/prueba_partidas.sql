-- Partidas: niños y mayores son dos partidas separadas y cambiar de edad,
-- ida y vuelta y muchas veces seguidas, nunca borra ni pisa ninguna.
insert into public.player_progress (user_id, slot, steps) values (:'ana', 'adultos', 500), (:'ana', 'ninos', 40);
select pg_temp.como(:'ana');

select pg_temp.debe((public.get_my_save()->>'slot') = 'adultos', 'Ana adulta juega la partida de mayores');
select pg_temp.debe((public.get_my_save()->>'steps')::int = 500, 'Ana adulta ve sus 500 pasos');

-- Cambios rápidos de edad, como prueba Oscar.
select public.change_age_group(null, 'kids_3_6');
select pg_temp.debe((public.get_my_save()->>'slot') = 'ninos', '3 a 6 juega la partida de niños');
select pg_temp.debe((public.get_my_save()->>'steps')::int = 40, 'la partida de niños tiene sus 40 pasos');
select public.change_age_group(null, 'kids_7_11');
select pg_temp.debe((public.get_my_save()->>'steps')::int = 40, '7 a 11 comparte la partida de niños');
select public.change_age_group(null, 'teens_12_17');
select pg_temp.debe((public.get_my_save()->>'steps')::int = 500, '12 a 17 comparte la partida de mayores');
select public.change_age_group(null, 'kids_3_6');
select public.change_age_group(null, 'adults');
select public.change_age_group(null, 'kids_7_11');
select public.change_age_group(null, 'adults');
select pg_temp.debe((public.get_my_save()->>'steps')::int = 500, 'tras muchos cambios, mayores sigue en 500');

reset role;
select pg_temp.debe((select count(*) from public.player_progress where user_id = :'ana') = 2,
  'siguen existiendo exactamente las dos partidas');
select pg_temp.debe((select steps from public.player_progress where user_id = :'ana' and slot = 'ninos') = 40,
  'la partida de niños no se tocó');

-- La Biblia se marca en la partida que se está jugando.
select pg_temp.como(:'ana');
select public.marcar_capitulo_leido('Juan', 3);
select public.change_age_group(null, 'kids_3_6');
select public.marcar_capitulo_leido('Génesis', 1);
select pg_temp.debe((select count(*) from public.bible_chapters_read where user_id = :'ana' and slot = 'adultos' and libro = 'Juan') = 1,
  'Juan 3 quedó en mayores');
select pg_temp.debe((select count(*) from public.bible_chapters_read where user_id = :'ana' and slot = 'ninos' and libro = 'Génesis') = 1,
  'Génesis 1 quedó en niños');
