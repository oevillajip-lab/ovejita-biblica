-- Preguntas sin repetir, más preguntas y avance del mapa de aventura.

-- ---------------------------------------------------------------------------
-- Preguntas ya vistas por cada jugador
-- ---------------------------------------------------------------------------
create table public.trivia_seen (
  user_id uuid not null references auth.users (id) on delete cascade,
  question_id bigint not null references public.trivia_questions (id) on delete cascade,
  times integer not null default 1,
  last_seen timestamptz not null default now(),
  primary key (user_id, question_id)
);

alter table public.trivia_seen enable row level security;
revoke insert, update, delete on public.trivia_seen from anon, authenticated;

create policy "trivia_seen: ver las propias"
  on public.trivia_seen for select
  to authenticated
  using ((select auth.uid()) = user_id);

-- Marca preguntas como vistas (uso interno).
create or replace function public.mark_trivia_seen(ids bigint[])
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.trivia_seen (user_id, question_id)
  select auth.uid(), unnest(ids)
  where auth.uid() is not null
  on conflict (user_id, question_id) do update
    set times = public.trivia_seen.times + 1, last_seen = now();
$$;

revoke execute on function public.mark_trivia_seen(bigint[]) from public, anon, authenticated;

-- Ronda: primero las que nunca vio, después las vistas hace más tiempo.
create or replace function public.get_trivia_round(round_size integer default 5)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  picked jsonb;
  ids bigint[];
begin
  if auth.uid() is null then
    return '[]'::jsonb;
  end if;

  with chosen as (
    select tq.id, tq.question, tq.options, tq.reference
    from public.trivia_questions tq
    join public.profiles p on p.user_id = auth.uid()
    left join public.trivia_seen s on s.question_id = tq.id and s.user_id = auth.uid()
    where tq.enabled and p.age_group = any (tq.age_groups)
    order by coalesce(s.times, 0), s.last_seen nulls first, random()
    limit least(greatest(round_size, 1), 10)
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', id, 'question', question, 'options', options, 'reference', reference)), '[]'::jsonb),
         array_agg(id)
    into picked, ids
  from chosen;

  if ids is not null then
    perform public.mark_trivia_seen(ids);
  end if;
  return picked;
end;
$$;

create or replace function public.get_trivia_question(p_category text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  q record;
begin
  if auth.uid() is null then
    return null;
  end if;

  select tq.id, tq.question, tq.options, tq.reference, tq.category into q
  from public.trivia_questions tq
  join public.profiles p on p.user_id = auth.uid()
  left join public.trivia_seen s on s.question_id = tq.id and s.user_id = auth.uid()
  where tq.enabled and tq.category = p_category and p.age_group = any (tq.age_groups)
  order by coalesce(s.times, 0), s.last_seen nulls first, random()
  limit 1;

  if not found then
    return null;
  end if;
  perform public.mark_trivia_seen(array[q.id]);
  return jsonb_build_object('id', q.id, 'question', q.question, 'options', q.options,
                            'reference', q.reference, 'category', q.category);
end;
$$;

revoke execute on function public.get_trivia_round(integer) from public, anon;
revoke execute on function public.get_trivia_question(text) from public, anon;
grant execute on function public.get_trivia_round(integer) to authenticated;
grant execute on function public.get_trivia_question(text) to authenticated;

-- ---------------------------------------------------------------------------
-- Más preguntas
-- ---------------------------------------------------------------------------
insert into public.trivia_questions (age_groups, category, question, options, correct_index, reference, explanation) values
-- 7 a 11 años
('{kids_7_11}', 'antiguo', '¿Qué apareció en el cielo como señal de la promesa de Dios después del diluvio?', '{"Una estrella","Un arco iris","Una nube negra","La luna"}', 1, 'Génesis 9', 'Dios puso el arco iris en las nubes como señal de su promesa.'),
('{kids_7_11}', 'antiguo', '¿Qué traía la paloma en el pico cuando volvió al arca?', '{"Una flor","Una ramita de olivo","Una piedra","Un pez"}', 1, 'Génesis 8', 'La paloma trajo una hoja de olivo: la tierra ya se estaba secando.'),
('{kids_7_11}', 'antiguo', '¿Qué le regaló Jacob a su hijo José?', '{"Una espada","Un camello","Una túnica de colores","Una corona"}', 2, 'Génesis 37', 'Jacob le hizo a José una túnica especial de muchos colores.'),
('{kids_7_11}', 'antiguo', '¿Dónde pusieron al bebé Moisés para salvarlo?', '{"En una canasta en el río","En una cueva","En un árbol","En un barco grande"}', 0, 'Éxodo 2', 'Su mamá lo puso en una canasta entre los juncos del río Nilo.'),
('{kids_7_11}', 'milagros', '¿Qué comida mandó Dios del cielo en el desierto?', '{"Pizza","Maná","Manzanas","Arroz"}', 1, 'Éxodo 16', 'Cada mañana el pueblo juntaba el maná que Dios enviaba.'),
('{kids_7_11}', 'milagros', '¿Cuántas vueltas dio el pueblo a Jericó el séptimo día?', '{"Una","Tres","Siete","Diez"}', 2, 'Josué 6', 'El séptimo día dieron siete vueltas, tocaron las trompetas y gritaron.'),
('{kids_7_11}', 'personajes', '¿Qué trabajo tenía David cuando era joven?', '{"Pescador","Pastor de ovejas","Carpintero","Soldado"}', 1, '1 Samuel 16', 'David cuidaba las ovejas de su papá.'),
('{kids_7_11}', 'personajes', '¿Quién construyó el templo de Jerusalén?', '{"Salomón","Moisés","Noé","Pedro"}', 0, '1 Reyes 6', 'El rey Salomón, hijo de David, construyó el templo.'),
('{kids_7_11}', 'nuevo', '¿Qué guió a los sabios hasta donde estaba Jesús?', '{"Un ángel","Una estrella","Un mapa","Un camello"}', 1, 'Mateo 2', 'Los sabios siguieron la estrella hasta encontrar a Jesús.'),
('{kids_7_11}', 'nuevo', '¿Dónde acostaron a Jesús cuando nació?', '{"En una cama","En un pesebre","En un barco","En un palacio"}', 1, 'Lucas 2', 'María lo acostó en un pesebre porque no había lugar en la posada.'),
('{kids_7_11}', 'milagros', '¿Qué hizo Jesús con la tormenta en el lago?', '{"La calmó","Se escondió","La hizo más fuerte","Nada"}', 0, 'Marcos 4', 'Jesús dijo "¡Calla!" y el viento y las olas se calmaron.'),
('{kids_7_11}', 'nuevo', '¿Qué trabajo tenían Pedro y Andrés?', '{"Pastores","Pescadores","Reyes","Panaderos"}', 1, 'Mateo 4', 'Eran pescadores, y Jesús los invitó a seguirlo.'),
('{kids_7_11}', 'nuevo', '¿Qué pasó el domingo en la tumba de Jesús?', '{"Estaba cerrada","¡Estaba vacía porque Jesús resucitó!","Había soldados durmiendo","Nada"}', 1, 'Lucas 24', '¡Jesús resucitó! La tumba estaba vacía.'),
('{kids_7_11}', 'antiguo', '¿Qué le prometió Dios a Abraham que contara en el cielo?', '{"Las nubes","Los pájaros","Las estrellas","Los planetas"}', 2, 'Génesis 15', 'Dios le dijo que su familia sería tan grande como las estrellas.'),
('{kids_7_11}', 'personajes', '¿Quién fue el hijo que Dios le dio a Abraham y Sara?', '{"Isaac","José","David","Samuel"}', 0, 'Génesis 21', 'Isaac nació cuando Abraham y Sara ya eran muy ancianos.'),
-- 12 a 17 años y adultos
('{teens_12_17,adults}', 'antiguo', '¿De dónde salió Abraham cuando Dios lo llamó?', '{"Egipto","Ur de los caldeos","Jericó","Nínive"}', 1, 'Génesis 11-12', 'Abraham salió de Ur de los caldeos rumbo a Canaán.'),
('{teens_12_17,adults}', 'antiguo', '¿Por cuántas monedas de plata vendieron a José sus hermanos?', '{"10","20","30","50"}', 1, 'Génesis 37', 'Lo vendieron a unos mercaderes por veinte monedas de plata.'),
('{teens_12_17,adults}', 'antiguo', '¿Qué soñó el faraón que interpretó José?', '{"Siete vacas gordas y siete flacas","Doce estrellas","Una escalera al cielo","Un gran árbol"}', 0, 'Génesis 41', 'Las vacas y espigas anunciaban siete años de abundancia y siete de hambre.'),
('{teens_12_17,adults}', 'milagros', '¿Desde dónde le habló Dios a Moisés por primera vez?', '{"Desde una nube","Desde una zarza que ardía sin quemarse","Desde el mar","Desde una roca"}', 1, 'Éxodo 3', 'La zarza ardía pero no se consumía.'),
('{teens_12_17,adults}', 'antiguo', '¿Cuántos espías envió Moisés a explorar Canaán?', '{"Dos","Siete","Doce","Cuarenta"}', 2, 'Números 13', 'Envió a doce, uno por cada tribu; solo Josué y Caleb confiaron en Dios.'),
('{teens_12_17,adults}', 'personajes', '¿Quién escondió a los espías en Jericó?', '{"Débora","Rahab","Ester","Miriam"}', 1, 'Josué 2', 'Rahab los escondió en su techo y luego fue salvada.'),
('{teens_12_17,adults}', 'personajes', '¿Quién era el gran amigo de David, hijo del rey Saúl?', '{"Absalón","Jonatán","Natán","Samuel"}', 1, '1 Samuel 18', 'Jonatán y David hicieron un pacto de amistad.'),
('{teens_12_17,adults}', 'nuevo', '¿Qué regalos le llevaron los sabios a Jesús?', '{"Pan, vino y aceite","Oro, incienso y mirra","Plata, telas y perfume","Corderos y palomas"}', 1, 'Mateo 2', 'Le ofrecieron oro, incienso y mirra.'),
('{teens_12_17,adults}', 'nuevo', '¿A quiénes anunciaron primero los ángeles el nacimiento de Jesús?', '{"A los sacerdotes","A los pastores","Al rey Herodes","A los sabios"}', 1, 'Lucas 2', 'Los ángeles se aparecieron a pastores que cuidaban sus rebaños de noche.'),
('{teens_12_17,adults}', 'milagros', '¿Qué discípulo caminó un momento sobre el agua hacia Jesús?', '{"Juan","Pedro","Tomás","Mateo"}', 1, 'Mateo 14', 'Pedro caminó sobre el agua hasta que tuvo miedo y empezó a hundirse.'),
('{teens_12_17,adults}', 'nuevo', '¿Con qué recibió la gente a Jesús al entrar en Jerusalén?', '{"Con flores","Con ramas de palmera y mantos","Con trompetas","Con antorchas"}', 1, 'Juan 12', 'Tendieron mantos y ramas de palmera gritando "¡Hosanna!".'),
('{teens_12_17,adults}', 'nuevo', '¿Dónde oró Jesús antes de ser arrestado?', '{"En el templo","En el huerto de Getsemaní","En el monte Sinaí","En Betania"}', 1, 'Mateo 26', 'Jesús oró en el huerto de Getsemaní, en el monte de los Olivos.'),
('{teens_12_17,adults}', 'personajes', '¿Quiénes encontraron primero la tumba vacía?', '{"Los soldados","Unas mujeres que habían seguido a Jesús","Pedro y Juan","Los sacerdotes"}', 1, 'Lucas 24', 'Unas mujeres fueron temprano con perfumes y encontraron la tumba vacía.'),
('{teens_12_17,adults}', 'libros', '¿En qué libro se cuentan los viajes misioneros de Pablo?', '{"Romanos","Hechos","Gálatas","Apocalipsis"}', 1, 'Hechos 13-28', 'Hechos de los Apóstoles narra sus viajes.'),
('{teens_12_17,adults}', 'milagros', '¿Qué pidió Moisés y salió de la roca en el desierto?', '{"Fuego","Agua","Miel","Pan"}', 1, 'Éxodo 17', 'Moisés golpeó la roca y salió agua para el pueblo.');

-- ---------------------------------------------------------------------------
-- Avance del mapa de aventura
--   Las paradas se completan en orden. La primera vez dan premio completo;
--   repetirlas da un premio chico (con tope diario).
-- ---------------------------------------------------------------------------
create table public.map_progress (
  user_id uuid primary key references auth.users (id) on delete cascade,
  stops_done integer not null default 0 check (stops_done >= 0),
  stars jsonb not null default '{}'::jsonb,      -- { "índice": estrellas }
  replays_today integer not null default 0,
  replays_day date,
  updated_at timestamptz not null default now()
);

alter table public.map_progress enable row level security;
revoke insert, update, delete on public.map_progress from anon, authenticated;

create policy "map_progress: ver el propio"
  on public.map_progress for select
  to authenticated
  using ((select auth.uid()) = user_id);

create or replace function public.complete_stop(stop_index integer, earned_stars integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  stars_now integer := least(greatest(earned_stars, 0), 3);
  first_time boolean;
  r_steps integer := 0;
  r_food integer := 0;
  r_coins integer := 0;
  replays integer;
  totals jsonb;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  insert into public.map_progress (user_id) values (auth.uid()) on conflict (user_id) do nothing;
  select * into mp from public.map_progress where user_id = auth.uid() for update;

  if stop_index < 0 or stop_index > mp.stops_done then
    return jsonb_build_object('ok', false, 'reason', 'locked', 'stops_done', mp.stops_done);
  end if;

  first_time := stop_index = mp.stops_done;
  replays := case when mp.replays_day = public.game_day() then mp.replays_today else 0 end;

  if first_time then
    r_steps := 20 + 5 * stars_now;
    r_food := 2;
    r_coins := case when stars_now >= 3 then 2 else 1 end;
  elsif replays < 10 then
    r_steps := 5;
    r_food := case when stars_now >= 3 then 1 else 0 end;
    replays := replays + 1;
  end if;

  update public.map_progress set
    stops_done = case when first_time then stops_done + 1 else stops_done end,
    stars = jsonb_set(stars, array[stop_index::text],
                      to_jsonb(greatest(coalesce((stars ->> stop_index::text)::integer, 0), stars_now))),
    replays_today = replays,
    replays_day = public.game_day(),
    updated_at = now()
  where user_id = auth.uid()
  returning * into mp;

  totals := public.give_rewards(r_steps, r_food, r_coins);

  return jsonb_build_object(
    'ok', true,
    'first_time', first_time,
    'stops_done', mp.stops_done,
    'stars', mp.stars,
    'steps_awarded', r_steps,
    'espigas_awarded', r_food,
    'talentos_awarded', r_coins
  ) || totals;
end;
$$;

revoke execute on function public.complete_stop(integer, integer) from public, anon;
grant execute on function public.complete_stop(integer, integer) to authenticated;
