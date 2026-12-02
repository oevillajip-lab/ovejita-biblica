-- Registro de errores de la app: cada teléfono manda los errores que le
-- pasan (no los de "sin conexión", que son normales) y acá se agrupan por
-- firma (dónde + mensaje), contando cuántas veces y a cuántos jugadores.
-- Así nos enteramos de una falla sin esperar a que alguien avise.
-- Límite: 40 errores nuevos por jugador por día; se guardan 30 días.

create table public.errores_app (
  id bigint generated always as identity primary key,
  firma text not null,
  user_id uuid references auth.users (id) on delete set null,
  version text not null default '',
  donde text not null,
  mensaje text not null,
  pila text not null default '',
  veces integer not null default 1 check (veces > 0),
  primera timestamptz not null default now(),
  ultima timestamptz not null default now(),
  notificado timestamptz,
  unique (firma, user_id)
);
create index errores_app_ultima_idx on public.errores_app (ultima desc);
create index errores_app_user_id_idx on public.errores_app (user_id);
alter table public.errores_app enable row level security;
-- Sin reglas: nadie la lee desde la app; solo entra por registrar_errores.

create or replace function public.registrar_errores(p_lista jsonb)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  e jsonb;
  hoy integer;
  n integer := 0;
  v_donde text;
  v_mensaje text;
begin
  if auth.uid() is null or jsonb_typeof(p_lista) <> 'array' then
    return 0;
  end if;
  delete from public.errores_app where ultima < now() - interval '30 days';
  select count(*) into hoy from public.errores_app
    where user_id = auth.uid() and primera > now() - interval '1 day';
  for e in select value from jsonb_array_elements(p_lista) limit 20 loop
    v_donde := left(coalesce(e->>'donde', ''), 120);
    v_mensaje := left(coalesce(e->>'mensaje', ''), 500);
    continue when v_donde = '' or v_mensaje = '';
    insert into public.errores_app as x (firma, user_id, version, donde, mensaje, pila, veces)
    select md5(v_donde || '|' || v_mensaje), auth.uid(), left(coalesce(e->>'version', ''), 30),
           v_donde, v_mensaje, left(coalesce(e->>'pila', ''), 4000),
           greatest(1, least(coalesce((e->>'veces')::integer, 1), 1000))
    where hoy + n < 40
       or exists (select 1 from public.errores_app y
                  where y.firma = md5(v_donde || '|' || v_mensaje) and y.user_id = auth.uid())
    on conflict (firma, user_id) do update
      set veces = least(x.veces + excluded.veces, 1000000), ultima = now(),
          version = excluded.version;
    if found then n := n + 1; end if;
  end loop;
  return n;
end;
$$;
revoke execute on function public.registrar_errores(jsonb) from public, anon;
grant execute on function public.registrar_errores(jsonb) to authenticated;

-- Correo diario al administrador: los errores que todavía no se avisaron,
-- agrupados (solo lectura). Después de mandar el correo se marcan con
-- errores_avisados(hasta_id), así si el correo falla no se pierde ninguno.
create or replace function public.errores_por_avisar()
returns table (donde text, mensaje text, version text, veces bigint, jugadores bigint,
               ultima timestamptz, pila text, hasta_id bigint)
language sql
stable
security definer
set search_path = ''
as $$
  select e.donde, e.mensaje, max(e.version), sum(e.veces)::bigint, count(distinct e.user_id), max(e.ultima),
         (array_agg(e.pila order by e.ultima desc))[1], max(e.id)
  from public.errores_app e
  where e.notificado is null
  group by e.donde, e.mensaje
  order by sum(e.veces) desc;
$$;
revoke execute on function public.errores_por_avisar() from public, anon, authenticated;

create or replace function public.errores_avisados(p_hasta_id bigint)
returns integer
language sql
security definer
set search_path = ''
as $$
  with m as (
    update public.errores_app set notificado = now()
    where notificado is null and id <= p_hasta_id
    returning 1
  )
  select count(*)::integer from m;
$$;
revoke execute on function public.errores_avisados(bigint) from public, anon, authenticated;
