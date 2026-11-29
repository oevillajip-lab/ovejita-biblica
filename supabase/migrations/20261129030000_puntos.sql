-- Sistema de puntos y niveles.
--
-- Los Pasos son la moneda (se gastan). Los Puntos son experiencia: solo
-- suben, marcan el nivel del jugador y servirán para rankings y duelos.
-- Los da únicamente el servidor; la app solo puede leerlos.
--
--   Respuesta correcta:  10 puntos + 2 por cada acierto seguido (hasta +10)
--   Respuesta incorrecta: 2 puntos (por participar)
--   Nivel: el nivel L empieza en 50 * L * (L - 1) puntos
--          (nivel 2 = 100, nivel 3 = 300, nivel 4 = 600, nivel 5 = 1000...)

create table public.player_points (
  user_id uuid primary key references auth.users (id) on delete cascade,
  points integer not null default 0 check (points >= 0),
  updated_at timestamptz not null default now()
);

alter table public.player_points enable row level security;
revoke insert, update, delete on public.player_points from anon, authenticated;

create policy "player_points: ver los propios"
  on public.player_points for select
  to authenticated
  using ((select auth.uid()) = user_id);

-- Nivel según los puntos (la app usa la misma fórmula para mostrar la barra).
create or replace function public.level_for_points(p integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(1, floor((1 + sqrt(1 + greatest(p, 0) / 12.5)) / 2)::integer);
$$;

-- Suma puntos al jugador actual. Uso interno: no se puede llamar desde la app.
create or replace function public.award_points(amount integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  total integer;
begin
  if auth.uid() is null or amount <= 0 then
    return 0;
  end if;
  insert into public.player_points (user_id, points) values (auth.uid(), amount)
  on conflict (user_id) do update
    set points = public.player_points.points + excluded.points, updated_at = now()
  returning points into total;
  return total;
end;
$$;

revoke execute on function public.award_points(integer) from public, anon, authenticated;

-- answer_trivia ahora también da puntos y devuelve el nivel.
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
  new_streak integer;
  pts integer;
  total_points integer;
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

  new_streak := case when is_correct then st.current_streak + 1 else 0 end;

  if is_correct then
    award := least(per_answer, greatest(daily_cap - st.steps_today, 0));
    pts := 10 + 2 * least(new_streak - 1, 5);
  else
    pts := 2;
  end if;

  update public.trivia_stats set
    answered = answered + 1,
    correct = correct + case when is_correct then 1 else 0 end,
    current_streak = new_streak,
    best_streak = greatest(best_streak, new_streak),
    steps_earned_total = steps_earned_total + award,
    steps_today = st.steps_today + award,
    steps_day = current_date,
    updated_at = now()
  where user_id = auth.uid();

  insert into public.wallets (user_id) values (auth.uid()) on conflict (user_id) do nothing;
  update public.wallets set balance = balance + award where user_id = auth.uid()
  returning balance into new_balance;

  total_points := public.award_points(pts);

  return jsonb_build_object(
    'ok', true,
    'correct', is_correct,
    'correct_index', q.correct_index,
    'explanation', q.explanation,
    'reference', q.reference,
    'steps_awarded', award,
    'balance', new_balance,
    'streak', new_streak,
    'points_awarded', pts,
    'points', total_points,
    'level', public.level_for_points(total_points)
  );
end;
$$;

revoke execute on function public.answer_trivia(bigint, smallint) from public, anon;
grant execute on function public.answer_trivia(bigint, smallint) to authenticated;
