-- Dentro de un mundo no se pregunta de qué libro es la cita.
--
-- El banco tiene 1103 preguntas del estilo «¿De qué libro de la Biblia es
-- esto? «cita»» cuya respuesta es el libro de su propia referencia. En la
-- ruleta son buenas: la cita puede venir de cualquier parte. Dentro de una
-- parada no, porque la parada ya se juega con las preguntas de un libro: si
-- el mundo es Génesis, la respuesta es Génesis siempre, y se acierta sin
-- leer la cita.
--
-- get_trivia_round recibe p_books solo cuando el que pregunta es una parada
-- (la ruleta usa get_trivia_question). Así que la regla es: con p_books, se
-- saltan las preguntas que se regalan. Se puede apagar desde el servidor.

insert into public.app_config (key, value)
values ('aventura', jsonb_build_object(
  'preguntas', jsonb_build_object(
    -- Dentro de un mundo, saltar las preguntas cuya respuesta es el nombre
    -- del libro del que salió la cita.
    'sin_regalar_el_libro', true
  )
))
on conflict (key) do update
  set value = public.app_config.value || excluded.value;

-- ---------------------------------------------------------------------------
-- Una pregunta «se regala» cuando su respuesta correcta es el libro de su
-- referencia: respuesta «Génesis», referencia «Génesis 31». Se compara con el
-- espacio incluido para que «Juan» no se coma «Juan 3» creyéndose «1 Juan 3».
create or replace function public._pregunta_se_regala(
  p_opciones text[],
  p_correcta smallint,
  p_referencia text
)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select case
    when p_referencia is null or p_opciones is null or p_correcta is null
      then false
    when p_correcta < 0 or p_correcta >= coalesce(array_length(p_opciones, 1), 0)
      then false
    else p_referencia = p_opciones[p_correcta + 1]
      or p_referencia like p_opciones[p_correcta + 1] || ' %'
  end;
$$;

comment on function public._pregunta_se_regala(text[], smallint, text) is
  'La respuesta correcta es el libro de la referencia de la propia pregunta.';

-- ---------------------------------------------------------------------------
-- Misma función que antes, con el filtro agregado en el where.
create or replace function public.get_trivia_round(
  round_size integer default 5,
  p_books text[] default null,
  p_formats text[] default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_age public.age_group;
  my_slot text := public.save_slot();
  n integer := least(greatest(round_size, 1), 10);
  ids bigint[] := '{}';
  more bigint[];
  picked jsonb;
  use_books boolean;
  use_formats boolean;
  allow_seen boolean;
  -- Con p_books el que pregunta es una parada: ahí la cita no puede delatar
  -- su libro. Sin p_books (ruleta, retos) la pregunta es legítima.
  sin_regalar boolean := p_books is not null and coalesce(
    (public._avn(array['preguntas', 'sin_regalar_el_libro'], 'true'::jsonb))
      ::boolean, true);
begin
  if auth.uid() is null then
    return '[]'::jsonb;
  end if;
  select age_group into my_age from public.profiles where user_id = auth.uid();

  -- 1) esos libros y tipos, no vistas   2) cualquier libro, esos tipos
  -- 3) esos libros, cualquier tipo      4) cualquier libro y tipo
  -- 5) solo paradas: las vistas hace más tiempo, de esos tipos
  for step in 1..5 loop
    exit when coalesce(array_length(ids, 1), 0) >= n;
    use_books := step in (1, 3);
    use_formats := step in (1, 2, 5);
    allow_seen := step = 5;
    continue when use_books and p_books is null;
    continue when step = 5 and p_books is null;
    continue when step in (3, 4) and p_formats is null;
    select array_agg(id) into more from (
      select tq.id
      from public.trivia_questions tq
      left join public.trivia_seen s on s.question_id = tq.id and s.user_id = auth.uid() and s.slot = my_slot
      where tq.enabled and my_age = any (tq.age_groups)
        and (not use_formats or p_formats is null or tq.format = any (p_formats))
        and (not use_books or tq.book = any (p_books))
        and (allow_seen or s.last_seen is null or s.last_seen < now() - interval '7 days')
        and not tq.id = any (ids)
        and (not sin_regalar or not public._pregunta_se_regala(
              tq.options, tq.correct_index, tq.reference))
      order by s.last_seen nulls first, random()
      limit n - coalesce(array_length(ids, 1), 0)
    ) x;
    ids := ids || coalesce(more, '{}');
  end loop;

  if coalesce(array_length(ids, 1), 0) = 0 then
    return '[]'::jsonb;
  end if;

  select jsonb_agg(jsonb_build_object(
           'id', tq.id, 'question', tq.question, 'options', tq.options,
           'reference', tq.reference, 'category', tq.category, 'format', tq.format)
           order by array_position(ids, tq.id))
    into picked
  from public.trivia_questions tq
  where tq.id = any (ids);

  perform public.mark_trivia_seen(ids);
  return picked;
end;
$$;

grant execute on function public.get_trivia_round(integer, text[], text[])
  to authenticated;
