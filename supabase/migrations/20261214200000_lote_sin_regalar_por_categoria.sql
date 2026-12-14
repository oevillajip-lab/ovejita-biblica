-- El servidor sabe a qué mundos va el jugador (p_libros: el actual y los que
-- siguen) y no manda, por ningún camino, preguntas cuya respuesta es el libro
-- de su propia cita: en Génesis «¿de qué libro es esto?» siempre sería
-- Génesis. La migración anterior lo hacía solo para las de libro; también
-- las de categoría de esos libros podían colarse.
create or replace function public.trivia_lote(
  p_libros text[] default null,
  p_excluir bigint[] default null,
  p_pedir integer default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := coalesce((select value from public.app_config where key = 'trivia_offline'), '{}'::jsonb);
  my_slot text := public.save_slot();
  my_age public.age_group;
  por_cat integer := least(greatest(coalesce((cfg ->> 'por_categoria')::integer, 25), 0), 200);
  por_libro integer := least(greatest(coalesce((cfg ->> 'por_libro')::integer, 12), 0), 50);
  tamano integer := least(greatest(coalesce((cfg ->> 'maximo')::integer, 400), 0), 1000);
  maximo integer;
  sin_regalar boolean := coalesce(
    (select (value -> 'preguntas' ->> 'sin_regalar_el_libro')::boolean
       from public.app_config where key = 'aventura'), true);
  ajustes jsonb := jsonb_build_object(
    'aviso_pocas', coalesce((cfg ->> 'aviso_pocas')::numeric, 0.8),
    'mundos_adelante', coalesce((cfg ->> 'mundos_adelante')::integer, 2),
    'repaso', coalesce((cfg ->> 'repaso')::boolean, true),
    'repaso_premios', coalesce((cfg ->> 'repaso_premios')::boolean, false),
    'renovar_horas', coalesce((cfg ->> 'renovar_horas')::integer, 24),
    'maximo', tamano);
  res jsonb;
begin
  maximo := case when p_pedir is null then tamano else least(greatest(p_pedir, 0), tamano) end;
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if coalesce((cfg ->> 'activo')::boolean, true) is false then
    return jsonb_build_object('ok', true, 'preguntas', '[]'::jsonb, 'ajustes', ajustes);
  end if;
  select age_group into my_age from public.profiles where user_id = auth.uid();

  with base as (
    select tq.id, tq.question, tq.options, tq.correct_index, tq.reference,
           tq.explanation, tq.category, tq.format, tq.book,
           coalesce(s.correct_once, false) as acertada, s.last_seen
    from public.trivia_questions tq
    left join public.trivia_seen s
      on s.question_id = tq.id and s.user_id = auth.uid() and s.slot = my_slot
    where tq.enabled and (my_age is null or my_age = any (tq.age_groups))
      -- Las que el teléfono ya tiene o ya jugó no se mandan otra vez.
      and not (tq.id = any (coalesce(p_excluir, '{}'::bigint[])))
  ), por_categoria as (
    -- De los libros de los mundos que se juegan (el actual y los que siguen)
    -- tampoco entran por acá las que regalan el libro.
    select id from (
      select id, row_number() over (
        partition by category order by acertada, last_seen nulls first, random()) as n
      from base
      where not (sin_regalar
                 and book = any (coalesce(p_libros, '{}'::text[]))
                 and public._pregunta_se_regala(options, correct_index, reference))) x
    where n <= por_cat
  ), por_libro_q as (
    -- Las de un mundo no regalan el libro: en Génesis, «¿de qué libro es
    -- esto?» siempre sería Génesis (mismo interruptor que get_trivia_round).
    select id from (
      select id, row_number() over (
        partition by book order by acertada, last_seen nulls first, random()) as n
      from base
      where book = any (coalesce(p_libros, '{}'::text[]))
        and not (sin_regalar and public._pregunta_se_regala(options, correct_index, reference))) x
    where n <= por_libro
  ), elegidas as (
    -- Primero las de los mundos que siguen (sin esas no se avanza).
    select id from (
      select id, 0 as orden from por_libro_q
      union all
      select id, 1 from por_categoria where id not in (select id from por_libro_q)
    ) u
    order by orden
    limit maximo
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', b.id, 'p', b.question, 'o', b.options, 'c', b.correct_index,
           'r', b.reference, 'e', b.explanation, 'cat', b.category,
           'f', b.format, 'l', b.book)), '[]'::jsonb)
    into res
  from base b join elegidas e on e.id = b.id;

  return jsonb_build_object('ok', true, 'preguntas', res, 'ajustes', ajustes);
end;
$$;

revoke execute on function public.trivia_lote(text[], bigint[], integer) from public, anon;
grant execute on function public.trivia_lote(text[], bigint[], integer) to authenticated;
