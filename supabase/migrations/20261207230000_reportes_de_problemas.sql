-- Reportar un problema desde el juego, y poder contestarle.
--
-- El jugador escribe un texto corto y llega acá. Se ve en el panel, con
-- quién lo mandó, y desde ahí se le responde: la respuesta le llega como
-- aviso dentro del juego (la campanita), que ya existe y muestra bien un
-- tipo que no conoce.
--
-- Qué se cuida:
--   * Largo máximo, para que no manden un libro.
--   * Cuántos por día, para que nadie inunde la bandeja.
--   * Se limpian los caracteres de control. El texto en sí NO se escapa acá:
--     el juego lo muestra como texto (Flutter no interpreta HTML) y el panel
--     tiene que mostrarlo como texto, nunca como HTML. Guardar el texto tal
--     cual es lo correcto; el cuidado va en quien lo muestra.

insert into public.app_config (key, value, description)
values ('soporte', jsonb_build_object(
  'largo_maximo', 500,
  'largo_minimo', 10,
  'por_dia', 3,
  'correo', 'ozkrv1@gmail.com'
), 'Reportes de problemas: límites y correo de contacto.')
on conflict (key) do update
  set value = public.app_config.value || excluded.value;

-- Quién puede entrar al panel. Aparte de 'testers', que es otra cosa: un
-- probador recibe todo para probar, un administrador contesta reportes.
insert into public.app_config (key, value, description)
values ('admins', '["ozkrv1@gmail.com"]'::jsonb,
        'Correos que pueden entrar al panel y contestar reportes.')
on conflict (key) do nothing;

create or replace function public._es_admin(p_user uuid default auth.uid())
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from auth.users u, public.app_config c
     where u.id = p_user and c.key = 'admins'
       and c.value ? lower(u.email));
$$;

comment on function public._es_admin(uuid) is
  'Está en app_config.admins: puede entrar al panel y contestar reportes.';

revoke execute on function public._es_admin(uuid)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
create table if not exists public.reportes (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  texto text not null,
  version text,
  estado text not null default 'nuevo'
    check (estado in ('nuevo', 'leido', 'respondido', 'cerrado')),
  respuesta text,
  respondido_en timestamptz,
  creado timestamptz not null default now()
);

comment on table public.reportes is
  'Problemas que mandan los jugadores desde el juego.';

create index if not exists reportes_estado_idx on public.reportes (estado, creado desc);
create index if not exists reportes_user_idx on public.reportes (user_id, creado desc);

alter table public.reportes enable row level security;

-- Cada uno ve los suyos. El panel no lee la tabla: usa reportes_ver, que
-- comprueba quién llama. Así _es_admin queda cerrada desde afuera.
drop policy if exists "ve sus reportes" on public.reportes;
create policy "ve sus reportes" on public.reportes
  for select using (user_id = auth.uid());

-- Se escribe solo por función, nunca directo.
revoke insert, update, delete on public.reportes from anon, authenticated;

-- ---------------------------------------------------------------------------
create or replace function public._sop(p_clave text, p_defecto jsonb)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select value -> p_clave from public.app_config
                    where key = 'soporte'), p_defecto);
$$;

revoke execute on function public._sop(text, jsonb)
  from public, anon, authenticated;

-- Mandar un reporte.
create or replace function public.reportar_problema(
  p_texto text,
  p_version text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  limpio text;
  maximo integer := (public._sop('largo_maximo', '500'))::integer;
  minimo integer := (public._sop('largo_minimo', '10'))::integer;
  por_dia integer := (public._sop('por_dia', '3'))::integer;
  cuantos integer;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'sin_sesion');
  end if;

  -- Fuera los caracteres de control (menos el salto de línea), y los
  -- espacios de más, que es como se disimula un texto larguísimo.
  limpio := regexp_replace(coalesce(p_texto, ''), '[\x00-\x09\x0B-\x1F\x7F]', ' ', 'g');
  limpio := btrim(regexp_replace(limpio, '[ \t]+', ' ', 'g'));
  limpio := regexp_replace(limpio, E'\n{3,}', E'\n\n', 'g');

  if length(limpio) < minimo then
    return jsonb_build_object('ok', false, 'reason', 'muy_corto',
                              'minimo', minimo);
  end if;
  if length(limpio) > maximo then
    return jsonb_build_object('ok', false, 'reason', 'muy_largo',
                              'maximo', maximo);
  end if;

  select count(*) into cuantos from public.reportes
   where user_id = auth.uid() and creado > now() - interval '1 day';
  if cuantos >= por_dia then
    return jsonb_build_object('ok', false, 'reason', 'muchos_hoy',
                              'por_dia', por_dia);
  end if;

  insert into public.reportes (user_id, texto, version)
  values (auth.uid(), limpio, left(coalesce(p_version, ''), 40));

  return jsonb_build_object('ok', true, 'quedan', por_dia - cuantos - 1);
end;
$$;

grant execute on function public.reportar_problema(text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- Para el panel: ver los reportes con quién los mandó.
create or replace function public.reportes_ver(
  p_estado text default null,
  p_limite integer default 50
)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when not public._es_admin() then '[]'::jsonb else
    coalesce((select jsonb_agg(f order by (f ->> 'id')::bigint desc) from (
      select jsonb_build_object(
        'id', r.id,
        'texto', r.texto,
        'version', r.version,
        'estado', r.estado,
        'respuesta', r.respuesta,
        'creado', r.creado,
        'pid', r.user_id,
        'nombre', coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'),
        'codigo', p.codigo,
        'liga', public._grupo_edad(r.user_id)
      ) as f
      from public.reportes r
      left join public.profiles p on p.user_id = r.user_id
      left join public.mascots m on m.user_id = r.user_id
      where p_estado is null or r.estado = p_estado
      order by r.id desc
      limit least(greatest(p_limite, 1), 200)
    ) x), '[]'::jsonb)
  end;
$$;

grant execute on function public.reportes_ver(text, integer) to authenticated;

-- Contestarle: le llega como aviso en la campanita del juego.
create or replace function public.reporte_responder(
  p_id bigint,
  p_texto text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.reportes;
  limpio text := btrim(regexp_replace(coalesce(p_texto, ''),
                       '[\x00-\x09\x0B-\x1F\x7F]', ' ', 'g'));
begin
  if not public._es_admin() then
    return jsonb_build_object('ok', false, 'reason', 'no_autorizado');
  end if;
  if length(limpio) < 2 then
    return jsonb_build_object('ok', false, 'reason', 'vacio');
  end if;

  select * into r from public.reportes where id = p_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;

  update public.reportes
     set respuesta = left(limpio, 1000), estado = 'respondido',
         respondido_en = now()
   where id = p_id;

  insert into public.avisos (user_id, tipo, titulo, cuerpo, datos)
  values (r.user_id, 'soporte', 'Respuesta a tu mensaje', left(limpio, 1000),
          jsonb_build_object('reporte_id', p_id));

  return jsonb_build_object('ok', true);
end;
$$;

grant execute on function public.reporte_responder(bigint, text) to authenticated;

-- Marcar leído o cerrado desde el panel.
create or replace function public.reporte_estado(p_id bigint, p_estado text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public._es_admin() then
    return jsonb_build_object('ok', false, 'reason', 'no_autorizado');
  end if;
  if p_estado not in ('nuevo', 'leido', 'respondido', 'cerrado') then
    return jsonb_build_object('ok', false, 'reason', 'estado_raro');
  end if;
  update public.reportes set estado = p_estado where id = p_id;
  return jsonb_build_object('ok', found);
end;
$$;

grant execute on function public.reporte_estado(bigint, text) to authenticated;
