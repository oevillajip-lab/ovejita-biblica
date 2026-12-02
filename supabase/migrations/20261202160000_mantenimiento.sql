-- Mantenimiento del servidor (auditoría del 2 de diciembre de 2026).
-- 1. Índices para las 13 claves foráneas que no tenían (borrar una cuenta o
--    buscar por usuario recorría la tabla entera).
-- 2. La regla de las historias vistas calcula el usuario una sola vez por
--    consulta y no una vez por fila.
-- 3. Se borran las funciones de los duelos viejos: la app ya no las usa (los
--    reemplazaron los desafíos). La tabla queda con sus datos; nada se borra.

create index if not exists cheat_alerts_user_id_idx on public.cheat_alerts (user_id);
create index if not exists daily_missions_template_id_idx on public.daily_missions (template_id);
create index if not exists desafio_marcas_user_id_idx on public.desafio_marcas (user_id);
create index if not exists desafio_turnos_user_id_idx on public.desafio_turnos (user_id);
create index if not exists duels_challenger_idx on public.duels (challenger);
create index if not exists duels_opponent_idx on public.duels (opponent);
create index if not exists friendships_addressee_idx on public.friendships (addressee);
create index if not exists mascots_character_id_idx on public.mascots (character_id);
create index if not exists rebano_invitaciones_de_idx on public.rebano_invitaciones (de);
create index if not exists rebano_invitaciones_user_id_idx on public.rebano_invitaciones (user_id);
create index if not exists rebano_solicitudes_user_id_idx on public.rebano_solicitudes (user_id);
create index if not exists rebanos_dueno_idx on public.rebanos (dueno);
create index if not exists trivia_seen_question_id_idx on public.trivia_seen (question_id);

drop policy if exists "historias vistas: ver las propias" on public.historias_vistas;
create policy "historias vistas: ver las propias" on public.historias_vistas
  for select to authenticated using (user_id = (select auth.uid()));

drop function if exists public.create_duel(uuid);
drop function if exists public.list_duels();
drop function if exists public.get_duel(bigint);
drop function if exists public.submit_duel(bigint, smallint[]);
drop function if exists public.decline_duel(bigint);
drop function if exists public.duel_questions(bigint[]);
