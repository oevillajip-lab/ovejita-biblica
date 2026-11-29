-- Trivia: preguntas en el servidor (la app nunca recibe la respuesta
-- correcta antes de contestar), estadísticas del jugador y Pasos con tope
-- diario para evitar trampas.

create table public.trivia_questions (
  id bigint generated always as identity primary key,
  age_groups public.age_group[] not null,
  question text not null,
  options text[] not null check (array_length(options, 1) between 2 and 4),
  correct_index smallint not null,
  reference text,
  explanation text,
  enabled boolean not null default true,
  created_at timestamptz not null default now(),
  check (correct_index >= 0 and correct_index < array_length(options, 1))
);

alter table public.trivia_questions enable row level security;
revoke all on public.trivia_questions from anon, authenticated;

create table public.trivia_stats (
  user_id uuid primary key references auth.users (id) on delete cascade,
  answered integer not null default 0,
  correct integer not null default 0,
  current_streak integer not null default 0,
  best_streak integer not null default 0,
  steps_earned_total integer not null default 0,
  steps_today integer not null default 0,
  steps_day date,
  updated_at timestamptz not null default now()
);

alter table public.trivia_stats enable row level security;
revoke insert, update, delete on public.trivia_stats from anon, authenticated;

create policy "trivia_stats: ver las propias"
  on public.trivia_stats for select
  to authenticated
  using ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- Pedir una ronda: preguntas al azar para el rango de edad del jugador,
-- SIN la respuesta correcta.
-- ---------------------------------------------------------------------------
create or replace function public.get_trivia_round(round_size integer default 5)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', q.id, 'question', q.question, 'options', q.options, 'reference', q.reference)), '[]'::jsonb)
  from (
    select tq.*
    from public.trivia_questions tq
    join public.profiles p on p.user_id = auth.uid()
    where tq.enabled and p.age_group = any (tq.age_groups)
    order by random()
    limit least(greatest(round_size, 1), 10)
  ) q;
$$;

-- ---------------------------------------------------------------------------
-- Responder: corrige, actualiza estadísticas y da 10 Pasos por respuesta
-- correcta, con un máximo de 200 Pasos por día.
-- choice = -1 significa que se acabó el tiempo.
-- ---------------------------------------------------------------------------
create or replace function public.answer_trivia(question_id bigint, choice smallint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.trivia_questions;
  st public.trivia_stats;
  is_correct boolean;
  award integer := 0;
  new_balance integer;
  daily_cap constant integer := 200;
  per_answer constant integer := 10;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select * into q from public.trivia_questions where id = question_id and enabled;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  is_correct := choice = q.correct_index;

  insert into public.trivia_stats (user_id) values (auth.uid()) on conflict (user_id) do nothing;
  select * into st from public.trivia_stats where user_id = auth.uid() for update;

  if st.steps_day is distinct from current_date then
    st.steps_today := 0;
  end if;

  if is_correct then
    award := least(per_answer, greatest(daily_cap - st.steps_today, 0));
  end if;

  update public.trivia_stats set
    answered = answered + 1,
    correct = correct + case when is_correct then 1 else 0 end,
    current_streak = case when is_correct then current_streak + 1 else 0 end,
    best_streak = greatest(best_streak, case when is_correct then current_streak + 1 else 0 end),
    steps_earned_total = steps_earned_total + award,
    steps_today = st.steps_today + award,
    steps_day = current_date,
    updated_at = now()
  where user_id = auth.uid();

  insert into public.wallets (user_id) values (auth.uid()) on conflict (user_id) do nothing;
  update public.wallets set balance = balance + award where user_id = auth.uid()
  returning balance into new_balance;

  return jsonb_build_object(
    'ok', true,
    'correct', is_correct,
    'correct_index', q.correct_index,
    'explanation', q.explanation,
    'reference', q.reference,
    'steps_awarded', award,
    'balance', new_balance
  );
end;
$$;

revoke execute on function public.get_trivia_round(integer) from public, anon;
revoke execute on function public.answer_trivia(bigint, smallint) from public, anon;
grant execute on function public.get_trivia_round(integer) to authenticated;
grant execute on function public.answer_trivia(bigint, smallint) to authenticated;

-- ---------------------------------------------------------------------------
-- Preguntas iniciales
-- ---------------------------------------------------------------------------
insert into public.trivia_questions (age_groups, question, options, correct_index, reference, explanation) values
-- 7 a 11 años
('{kids_7_11}', '¿Quién construyó un arca para salvar a su familia y a los animales?', '{Noé,Moisés,David,Abraham}', 0, 'Génesis 6-7', 'Dios le pidió a Noé que construyera un arca antes del diluvio.'),
('{kids_7_11}', 'Según Génesis 1, ¿en cuántos días creó Dios todo?', '{3,6,10,40}', 1, 'Génesis 1-2', 'Dios creó en seis días y el séptimo día descansó.'),
('{kids_7_11}', '¿Qué usó David para vencer al gigante Goliat?', '{"Una espada","Un arco","Una honda y una piedra","Una lanza"}', 2, '1 Samuel 17', 'David confió en Dios y venció a Goliat con una honda y una piedra.'),
('{kids_7_11}', '¿Qué animal se tragó a Jonás?', '{"Un león","Un gran pez","Un camello","Un águila"}', 1, 'Jonás 1', 'Dios envió un gran pez que se tragó a Jonás, y allí estuvo tres días.'),
('{kids_7_11}', '¿En qué pueblo nació Jesús?', '{Nazaret,Jerusalén,Belén,Egipto}', 2, 'Lucas 2', 'Jesús nació en Belén, la ciudad de David.'),
('{kids_7_11}', '¿Cuántos discípulos eligió Jesús para que estuvieran con él?', '{7,10,12,40}', 2, 'Lucas 6', 'Jesús eligió a doce discípulos, a quienes llamó apóstoles.'),
('{kids_7_11}', '¿A quién echaron al foso de los leones?', '{Pedro,Daniel,Elías,Jonás}', 1, 'Daniel 6', 'Daniel siguió orando a Dios y Dios cerró la boca de los leones.'),
('{kids_7_11}', 'Cuando el pueblo de Israel salió de Egipto, ¿qué abrió Dios para que pasaran?', '{"El mar Rojo","Una montaña","Un gran muro","Una cueva"}', 0, 'Éxodo 14', 'Dios abrió el mar Rojo y el pueblo pasó en seco.'),
('{kids_7_11}', '¿Cuántos panes y peces había cuando Jesús alimentó a la multitud?', '{"5 panes y 2 peces","7 panes y 3 peces","12 panes y 5 peces","2 panes y 1 pez"}', 0, 'Juan 6', 'Un muchacho tenía cinco panes y dos peces, y Jesús alimentó a miles de personas.'),
('{kids_7_11}', '¿Quién fue la mamá de Jesús?', '{Marta,María,Sara,Rut}', 1, 'Lucas 1', 'El ángel Gabriel le anunció a María que sería la madre de Jesús.'),
('{kids_7_11}', '¿Cómo se llamó el primer hombre que creó Dios?', '{Abel,Noé,Adán,Caín}', 2, 'Génesis 2', 'Dios formó a Adán del polvo de la tierra.'),
('{kids_7_11}', 'En la parábola de la oveja perdida, ¿cuántas ovejas tenía el pastor?', '{10,50,100,1000}', 2, 'Lucas 15', 'El pastor dejó las noventa y nueve para buscar a la que se había perdido.'),
-- 12 a 17 años y adultos
('{teens_12_17,adults}', '¿A quién se atribuye la mayor cantidad de salmos?', '{David,Salomón,Moisés,Asaf}', 0, 'Libro de los Salmos', 'Muchos salmos llevan en su título el nombre de David.'),
('{teens_12_17,adults}', '¿Qué libro de la Biblia tiene más capítulos?', '{Génesis,Isaías,Salmos,Jeremías}', 2, 'Salmos', 'Salmos tiene 150 capítulos.'),
('{teens_12_17,adults}', '¿Cuántos libros tiene el Nuevo Testamento?', '{22,27,39,66}', 1, 'Nuevo Testamento', 'El Nuevo Testamento tiene 27 libros.'),
('{teens_12_17,adults}', '¿Quién negó conocer a Jesús tres veces?', '{Judas,Tomás,Pedro,Juan}', 2, 'Lucas 22', 'Pedro negó a Jesús tres veces antes de que cantara el gallo.'),
('{teens_12_17,adults}', '¿Camino a qué ciudad tuvo Saulo su encuentro con Jesús?', '{Damasco,Antioquía,Roma,Corinto}', 0, 'Hechos 9', 'Saulo iba a Damasco cuando una luz del cielo lo rodeó.'),
('{teens_12_17,adults}', '¿Qué profeta enfrentó a los profetas de Baal en el monte Carmelo?', '{Eliseo,Elías,Isaías,Jeremías}', 1, '1 Reyes 18', 'Elías oró y Dios respondió con fuego del cielo.'),
('{teens_12_17,adults}', '¿Quién le dijo a su suegra "donde tú vayas, iré yo"?', '{Ester,Noemí,Rut,María}', 2, 'Rut 1', 'Rut decidió quedarse con Noemí y seguir a su Dios.'),
('{teens_12_17,adults}', 'Según el Evangelio de Juan, ¿cuál fue la primera señal milagrosa de Jesús?', '{"Sanar a un ciego","Convertir el agua en vino","Multiplicar los panes","Caminar sobre el agua"}', 1, 'Juan 2', 'En una boda en Caná, Jesús convirtió el agua en vino.'),
('{teens_12_17,adults}', '¿Cuántos años anduvo el pueblo de Israel por el desierto?', '{7,12,40,70}', 2, 'Números 14', 'Israel anduvo cuarenta años por el desierto antes de entrar a Canaán.'),
('{teens_12_17,adults}', '¿Qué reina arriesgó su vida para salvar a su pueblo?', '{Jezabel,Ester,"La reina de Sabá",Vasti}', 1, 'Ester 4', 'Ester se presentó ante el rey sin ser llamada para interceder por su pueblo.'),
('{teens_12_17,adults}', '¿Quién fue vendido por sus hermanos y llegó a gobernar en Egipto?', '{Benjamín,Jacob,Moisés,José}', 3, 'Génesis 37-41', 'José fue vendido como esclavo y Dios lo llevó a ser gobernador de Egipto.'),
('{teens_12_17,adults}', '¿Qué libro viene justo después de los cuatro Evangelios?', '{Romanos,Hechos,Apocalipsis,Gálatas}', 1, 'Hechos', 'Hechos de los Apóstoles cuenta el comienzo de la iglesia.'),
('{adults}', '¿Cuál es el libro más corto del Antiguo Testamento?', '{Rut,Jonás,Abdías,Hageo}', 2, 'Abdías', 'Abdías tiene un solo capítulo de 21 versículos.'),
('{teens_12_17,adults}', '¿Qué discípulo dijo que no creería hasta ver las marcas de los clavos?', '{Tomás,Felipe,Andrés,Mateo}', 0, 'Juan 20', 'Tomás dudó, y Jesús se le apareció ocho días después.');

update public.games set enabled = true, age_groups = '{kids_7_11,teens_12_17,adults}' where id = 'trivia';
