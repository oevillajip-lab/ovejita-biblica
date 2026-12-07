-- Premios de cualquier tipo y retos programables, todo desde el servidor.
--
-- 1) Un premio es siempre el mismo objeto, venga de donde venga (un logro,
--    un reto, más adelante cualquier otra cosa):
--
--      {"talentos": 5, "espigas": 10, "lamparas": 1,
--       "accesorio": "turbante-dorado"}          (o "accesorios": [..])
--
--    Un número suelto sigue valiendo como talentos, así los logros de antes
--    no cambian. Un accesorio que no está en el catálogo no se entrega (un
--    error de tipeo no regala algo que no existe).
--
-- 2) Retos: «juega rompecabezas 5 veces hoy», «la trivia sin equivocarte»,
--    «junta 50 aciertos esta semana». Se cargan en la tabla `retos` con su
--    juego, qué se cuenta, la meta, las fechas y el premio. El servidor cuenta
--    con las partidas (plays, con sus datos de partida_datos), entrega el
--    premio una sola vez y avisa. Un premio que se da solo en una fecha (el
--    turbante dorado de hoy) es un reto con `desde`/`hasta`: después ya no se
--    puede ganar, salvo que se vuelva a cargar.

-- ---------------------------------------------------------------------------
-- Las estrellas de cada partida también quedan en sus datos: así un reto
-- puede pedir «con 3 estrellas».
update public.app_config
   set value = jsonb_set(value, '{claves}', (value -> 'claves') || '["estrellas"]'::jsonb)
 where key = 'partida_datos'
   and not (value -> 'claves') ? 'estrellas';

-- ---------------------------------------------------------------------------
-- El premio en su forma única. Lo que no es premio, se descarta.
create or replace function public._premio_normal(p jsonb)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  r jsonb := '{}'::jsonb;
  k text;
  n integer;
  acc jsonb := '[]'::jsonb;
begin
  if p is null or jsonb_typeof(p) = 'null' then
    return r;
  end if;
  if jsonb_typeof(p) = 'number' then
    n := greatest(floor((p #>> '{}')::numeric), 0)::integer;
    return case when n > 0 then jsonb_build_object('talentos', n) else r end;
  end if;
  if jsonb_typeof(p) <> 'object' then
    return r;
  end if;
  foreach k in array array['talentos', 'espigas', 'lamparas'] loop
    if jsonb_typeof(p -> k) = 'number' then
      n := greatest(floor((p ->> k)::numeric), 0)::integer;
      if n > 0 then
        r := r || jsonb_build_object(k, n);
      end if;
    end if;
  end loop;
  if jsonb_typeof(p -> 'accesorio') = 'string' then
    acc := acc || jsonb_build_array(p -> 'accesorio');
  end if;
  if jsonb_typeof(p -> 'accesorios') = 'array' then
    acc := acc || coalesce((select jsonb_agg(x) from jsonb_array_elements(p -> 'accesorios') x
                             where jsonb_typeof(x) = 'string'), '[]'::jsonb);
  end if;
  if jsonb_array_length(acc) > 0 then
    r := r || jsonb_build_object('accesorios', acc);
  end if;
  return r;
end;
$$;

-- «+5 talentos · +10 espigas · Turbante dorado», con los nombres de la
-- economía de app_config (nada escrito a mano).
create or replace function public._premio_texto(p jsonb)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  with nombres as (
    select coalesce(value, '{}'::jsonb) e from public.app_config where key = 'economy'
  )
  select nullif(concat_ws(' · ',
    case when (p ->> 'talentos') is not null then
      '+' || (p ->> 'talentos') || ' ' || lower(coalesce((select e ->> 'coins' from nombres), 'talentos')) end,
    case when (p ->> 'espigas') is not null then
      '+' || (p ->> 'espigas') || ' ' || lower(coalesce((select e ->> 'food' from nombres), 'espigas')) end,
    case when (p ->> 'lamparas') is not null then
      '+' || (p ->> 'lamparas') || case when (p ->> 'lamparas') = '1' then ' lámpara' else ' lámparas' end end,
    (select string_agg(coalesce(c.nombre, a.id), ' · ')
       from jsonb_array_elements_text(coalesce(p -> 'accesorios', '[]'::jsonb)) as a(id)
       left join public.accessory_catalog c on c.id = a.id)
  ), '');
$$;
revoke execute on function public._premio_texto(jsonb) from public, anon, authenticated;

-- Entrega el premio a la partida (p_slot) del jugador. Devuelve lo que de
-- verdad entregó (sin los accesorios que no existen).
create or replace function public._dar_premio(p_user uuid, p_slot text, p_premio jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  pr jsonb := public._premio_normal(p_premio);
  dados jsonb := '[]'::jsonb;
  a text;
  tope integer := coalesce((public.lamparas_cfg() ->> 'tope')::integer, 12);
  lamps_max integer := public._eco('{lamparas,max}', 5)::integer;
  t integer := coalesce((pr ->> 'talentos')::integer, 0);
  e integer := coalesce((pr ->> 'espigas')::integer, 0);
  l integer := coalesce((pr ->> 'lamparas')::integer, 0);
begin
  if p_user is null or pr = '{}'::jsonb then
    return '{}'::jsonb;
  end if;
  if t > 0 or e > 0 or l > 0 then
    update public.wallets
       set talentos = talentos + t,
           espigas = espigas + e,
           lamps = least(greatest(tope, lamps), lamps + l),
           lamps_at = case when lamps + l >= lamps_max then now() else lamps_at end,
           updated_at = now()
     where user_id = p_user and slot = p_slot;
  end if;
  for a in select jsonb_array_elements_text(coalesce(pr -> 'accesorios', '[]'::jsonb)) loop
    continue when not exists (select 1 from public.accessory_catalog c where c.id = a);
    insert into public.accessory_inventory as inv (user_id, accessory_id)
    values (p_user, a)
    on conflict (user_id, accessory_id) do update set qty = inv.qty + 1;
    dados := dados || to_jsonb(a);
  end loop;
  pr := pr - 'accesorios';
  if jsonb_array_length(dados) > 0 then
    pr := pr || jsonb_build_object('accesorios', dados);
  end if;
  return pr;
end;
$$;
revoke execute on function public._dar_premio(uuid, text, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Logros: el premio puede ser de cualquier tipo.
alter table public.logros_ganados
  add column if not exists regalo jsonb not null default '{}'::jsonb;

create or replace function public._logros_revisar(p_user uuid, p_slot text)
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
declare
  v jsonb := public._logros_valores(p_user, p_slot);
  nuevos text[] := '{}';
  l jsonb;
  pr jsonb;
  dado jsonb;
  total jsonb := '{}'::jsonb;
  k text;
  primero text;
  titulo text;
  cuerpo text;
begin
  for l in
    select x from jsonb_array_elements(coalesce(
      (select value -> 'logros' from public.app_config where key = 'logros'), '[]'::jsonb)) x
  loop
    continue when coalesce((l ->> 'apagado')::boolean, false);
    continue when coalesce((v ->> (l ->> 'cuenta'))::integer, 0) < greatest(coalesce((l ->> 'meta')::integer, 1), 1);
    pr := public._premio_normal(l -> 'premio');
    insert into public.logros_ganados (user_id, slot, logro, premio, regalo)
    values (p_user, p_slot, l ->> 'id', coalesce((pr ->> 'talentos')::integer, 0), pr)
    on conflict do nothing;
    if found then
      nuevos := nuevos || (l ->> 'id');
      primero := coalesce(primero, l ->> 'nombre');
      dado := public._dar_premio(p_user, p_slot, pr);
      -- Suma de todo lo ganado, para un solo aviso.
      foreach k in array array['talentos', 'espigas', 'lamparas'] loop
        if dado ? k then
          total := total || jsonb_build_object(k,
            coalesce((total ->> k)::integer, 0) + (dado ->> k)::integer);
        end if;
      end loop;
      if dado ? 'accesorios' then
        total := total || jsonb_build_object('accesorios',
          coalesce(total -> 'accesorios', '[]'::jsonb) || (dado -> 'accesorios'));
      end if;
    end if;
  end loop;
  if cardinality(nuevos) = 0 then
    return nuevos;
  end if;
  titulo := case when cardinality(nuevos) = 1 then '¡Nuevo logro!'
                 else '¡' || cardinality(nuevos) || ' logros nuevos!' end;
  cuerpo := case when cardinality(nuevos) = 1 then primero else 'Entra a Logros para verlos' end
            || coalesce(' · ' || public._premio_texto(total), '');
  perform public._aviso(p_user, 'logro', titulo, cuerpo,
    jsonb_build_object('ir', 'logros', 'premio', total));
  insert into public.notificaciones (user_id, titulo, cuerpo, datos)
  values (p_user, titulo,
    case when cardinality(nuevos) = 1 then primero else 'Entra a Logros para verlos' end,
    jsonb_build_object('type', 'logro', 'ir', 'logros'));
  return nuevos;
end;
$$;
revoke execute on function public._logros_revisar(uuid, text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Retos.
create table if not exists public.retos (
  id bigint generated always as identity primary key,
  titulo text not null,
  texto text not null default '',
  imagen text,
  -- Qué partidas cuentan: el id del juego (plays.game: rompecabezas, honda…),
  -- el tipo (trivia, parada, girar, minijuego) o 'todos'.
  juego text not null default 'todos',
  -- 'partidas': cuántas partidas que cumplen; 'suma': suma el dato de todas.
  cuenta text not null default 'partidas' check (cuenta in ('partidas', 'suma')),
  -- Dato de la partida (errores, aciertos, estrellas, corazones…) que se
  -- suma o que tiene que estar entre minimo y maximo para que la partida
  -- cuente. Ejemplo «sin equivocarte»: dato errores, maximo 0.
  dato text,
  minimo numeric,
  maximo numeric,
  meta integer not null default 1 check (meta >= 1),
  premio jsonb not null default '{}'::jsonb,
  desde timestamptz not null default now(),
  hasta timestamptz not null,
  -- Vacío = todos; si no, grupos de edad (como en eventos).
  edades text[] not null default '{}',
  -- A dónde lleva «¡Jugar!» (los destinos de siempre: juego:rompecabezas,
  -- trivia, mapa…). Vacío: sin botón.
  ir text,
  orden integer not null default 0,
  activo boolean not null default true,
  creado timestamptz not null default now(),
  check (cuenta = 'partidas' or dato is not null),
  check (hasta > desde)
);

comment on table public.retos is
  'Retos con premio: qué juego, qué se cuenta, la meta, las fechas y el premio.';

alter table public.retos enable row level security;
revoke all on public.retos from anon, authenticated;

create table if not exists public.retos_cumplidos (
  reto_id bigint not null references public.retos (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  regalo jsonb not null default '{}'::jsonb,
  cuando timestamptz not null default now(),
  primary key (reto_id, user_id, slot)
);

alter table public.retos_cumplidos enable row level security;
revoke all on public.retos_cumplidos from anon, authenticated;

-- Para quién es el reto ahora mismo.
create or replace function public._reto_para(r public.retos, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select r.activo and now() >= r.desde and now() < r.hasta
     and (cardinality(r.edades) = 0
          or (select p.age_group::text from public.profiles p where p.user_id = p_user) = any (r.edades));
$$;
revoke execute on function public._reto_para(public.retos, uuid) from public, anon, authenticated;

-- Cuánto lleva: partidas jugadas dentro de las fechas del reto. Una partida
-- cuenta cuando terminó o ya mandó sus datos (los datos llegan al final).
create or replace function public._reto_avance(r public.retos, p_user uuid, p_slot text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(floor(case when r.cuenta = 'suma'
                     then sum(coalesce((p.datos ->> r.dato)::numeric, 0))
                     else count(*) end), 0)::integer
    from public.plays p
   where p.user_id = p_user and p.slot = p_slot
     and p.started_at >= r.desde and p.started_at < r.hasta
     and (p.finished_at is not null or p.datos <> '{}'::jsonb)
     and (r.juego = 'todos' or p.game = r.juego or p.kind = r.juego)
     and (r.cuenta = 'suma' or r.dato is null
          or (p.datos ? r.dato
              and (r.minimo is null or (p.datos ->> r.dato)::numeric >= r.minimo)
              and (r.maximo is null or (p.datos ->> r.dato)::numeric <= r.maximo)));
$$;
revoke execute on function public._reto_avance(public.retos, uuid, text) from public, anon, authenticated;

-- Entrega los retos cumplidos que todavía no se pagaron. Devuelve los nuevos.
create or replace function public._retos_revisar(p_user uuid, p_slot text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.retos;
  dado jsonb;
  nuevos jsonb := '[]'::jsonb;
begin
  for r in
    select * from public.retos x
     where public._reto_para(x, p_user)
       and not exists (select 1 from public.retos_cumplidos c
                        where c.reto_id = x.id and c.user_id = p_user and c.slot = p_slot)
     order by x.orden, x.id
  loop
    continue when public._reto_avance(r, p_user, p_slot) < r.meta;
    insert into public.retos_cumplidos (reto_id, user_id, slot)
    values (r.id, p_user, p_slot)
    on conflict do nothing;
    continue when not found;
    dado := public._dar_premio(p_user, p_slot, r.premio);
    update public.retos_cumplidos set regalo = dado
     where reto_id = r.id and user_id = p_user and slot = p_slot;
    nuevos := nuevos || jsonb_build_object('id', r.id, 'titulo', r.titulo,
                                           'imagen', r.imagen, 'premio', dado);
    perform public._aviso(p_user, 'reto', '¡Reto cumplido!',
      r.titulo || coalesce(' · ' || public._premio_texto(dado), ''),
      jsonb_build_object('ir', 'retos', 'premio', dado));
  end loop;
  return nuevos;
end;
$$;
revoke execute on function public._retos_revisar(uuid, text) from public, anon, authenticated;

-- La app la llama al terminar una partida: si cumplió un reto, lo festeja.
create or replace function public.retos_revisar()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return '[]'::jsonb;
  end if;
  return public._retos_revisar(auth.uid(), public.save_slot());
end;
$$;
grant execute on function public.retos_revisar() to authenticated;

-- La pantalla Retos: los vigentes con lo que lleva, y los que acaba de
-- cumplir (para festejarlos al entrar).
create or replace function public.retos_estado()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  sl text := public.save_slot();
  nuevos jsonb;
begin
  if me is null then
    return jsonb_build_object('retos', '[]'::jsonb, 'nuevos', '[]'::jsonb);
  end if;
  nuevos := public._retos_revisar(me, sl);
  return jsonb_build_object(
    'nuevos', nuevos,
    'retos', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', r.id, 'titulo', r.titulo, 'texto', r.texto,
               'imagen', r.imagen, 'juego', r.juego, 'meta', r.meta,
               'avance', least(public._reto_avance(r, me, sl), r.meta),
               'premio', public._premio_normal(r.premio),
               'hasta', r.hasta, 'ir', r.ir,
               'cumplido', c.reto_id is not null)
             order by (c.reto_id is not null), r.orden, r.hasta, r.id)
        from public.retos r
        left join public.retos_cumplidos c
          on c.reto_id = r.id and c.user_id = me and c.slot = sl
       where public._reto_para(r, me)), '[]'::jsonb));
end;
$$;
grant execute on function public.retos_estado() to authenticated;
