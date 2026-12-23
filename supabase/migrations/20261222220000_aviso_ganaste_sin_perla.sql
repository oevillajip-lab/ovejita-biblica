-- Quien gana un desafío antes del nivel que da perlas (semillas.nivel_perlas)
-- no recibía ninguna explicación: ganaba y la perla no aparecía. Ahora, cada
-- vez que gana sin perla por su nivel, le llega una notificación y un aviso
-- en la campanita con los pasos que le faltan. Al llegar al nivel deja de
-- llegar (ya gana perlas). El texto vive en app_config (desafios.aviso_sin_perla)
-- con {rival}, {pasos} y {nivel}: se cambia desde el servidor.

update public.app_config
set value = value || jsonb_build_object('aviso_sin_perla', jsonb_build_object(
  '_ayuda', 'Aviso al ganar un desafío antes del nivel de las perlas. {rival}: a quién le ganó; {pasos}: pasos que le faltan; {nivel}: el nivel que da perlas.',
  'titulo', '🏆 ¡Le ganaste a {rival}!',
  'texto', 'Te faltan {pasos} pasos para el nivel {nivel}: desde ahí cada victoria te da una perla y entras en la liga. ¡Sigue jugando!'))
where key = 'desafios';

-- Los pasos mínimos para llegar al nivel [p_nivel] (con la misma regla que
-- level_for_steps, sea por lista o por fórmula).
create or replace function public._pasos_para_nivel(p_nivel integer)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  bajo integer := 0;
  alto integer := 1;
  medio integer;
begin
  if p_nivel <= 1 then
    return 0;
  end if;
  while public.level_for_steps(alto) < p_nivel loop
    bajo := alto;
    alto := alto * 2;
  end loop;
  while bajo < alto loop
    medio := (bajo + alto) / 2;
    if public.level_for_steps(medio) >= p_nivel then
      alto := medio;
    else
      bajo := medio + 1;
    end if;
  end loop;
  return alto;
end;
$$;
revoke execute on function public._pasos_para_nivel(integer) from public, anon, authenticated;

-- Pasos que tiene el jugador en la partida de su edad (igual que _perla_ok).
create or replace function public._pasos_de(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select pp.steps from public.player_progress pp
    where pp.user_id = p_user
      and pp.slot = case when (select p.age_group from public.profiles p where p.user_id = p_user)
                              in ('teens_12_17', 'adults') then 'adultos' else 'ninos' end), 0);
$$;
revoke execute on function public._pasos_de(uuid) from public, anon, authenticated;

create or replace function public._aviso_ganaste_sin_perla()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._desafio_cfg() -> 'aviso_sin_perla';
  nivel integer := public._sem('{nivel_perlas}', 3)::integer;
  perdedor uuid;
  faltan integer;
  titulo text;
  texto text;
begin
  if new.ganador is null or cfg is null or public._perla_ok(new.ganador) then
    return new;
  end if;
  perdedor := case when new.ganador = new.retador then new.rival else new.retador end;
  faltan := greatest(public._pasos_para_nivel(nivel) - public._pasos_de(new.ganador), 1);
  titulo := replace(replace(replace(cfg ->> 'titulo',
    '{rival}', public._desafio_nombre(perdedor)), '{pasos}', faltan::text), '{nivel}', nivel::text);
  texto := replace(replace(replace(cfg ->> 'texto',
    '{rival}', public._desafio_nombre(perdedor)), '{pasos}', faltan::text), '{nivel}', nivel::text);
  perform public._aviso(new.ganador, 'sin_perla', titulo, texto, jsonb_build_object('ir', 'jugar'));
  insert into public.notificaciones (user_id, titulo, cuerpo, datos)
  values (new.ganador, left(titulo, 80), left(texto, 160), jsonb_build_object('type', 'sin_perla', 'ir', 'jugar'));
  return new;
end;
$$;
revoke execute on function public._aviso_ganaste_sin_perla() from public, anon, authenticated;

drop trigger if exists desafios_ganaste_sin_perla on public.desafios;
create trigger desafios_ganaste_sin_perla
  after update of estado on public.desafios
  for each row
  when (old.estado is distinct from 'terminado' and new.estado = 'terminado')
  execute function public._aviso_ganaste_sin_perla();
