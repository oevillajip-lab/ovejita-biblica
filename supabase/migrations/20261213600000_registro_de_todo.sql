-- El registro de todo: un libro donde el SERVIDOR anota cada cosa que gana,
-- pierde o hace un jugador, con cuándo, cuánto, el saldo que quedó y de
-- dónde salió (qué función lo dio: una parada, la tienda, un logro, un
-- intercambio, una jugada...). Se anota solo, con disparadores sobre las
-- tablas donde vive cada cosa, así que no depende de acordarse de anotar en
-- cada función nueva. No se edita ni se borra.
--
--   tipo       talentos · espigas · lamparas · accesorio · logro · parada ·
--              zona · jugada · record
--   cambio     lo que sumó (+) o restó (−); en accesorios, las unidades
--   saldo      cuánto quedó (billetera) o cuántos hay (accesorio)
--   detalle    qué accesorio, qué logro, qué parada, qué juego
--   origen     la función del servidor que lo hizo («tienda_comprar»,
--              «aprobar_parada»…); «historico» lo anterior a este registro
--
-- Lo que el juego manda por detrás sin pasar por el servidor (cada toque
-- dentro de un minijuego) no llega acá: el servidor registra cada partida,
-- su resultado y lo que dio (tabla plays y estas anotaciones).

create table if not exists public.registro (
  id bigserial primary key,
  creado timestamptz not null default now(),
  user_id uuid not null,
  slot text,
  tipo text not null,
  cambio numeric,
  saldo numeric,
  detalle text,
  origen text not null,
  actor uuid,
  datos jsonb not null default '{}'::jsonb
);
create index if not exists registro_jugador on public.registro (user_id, creado desc);
create index if not exists registro_tipo on public.registro (tipo, creado desc);
alter table public.registro enable row level security;
revoke all on public.registro from anon, authenticated;

-- Lo anotado no se corrige ni se borra.
create or replace function public._registro_no_se_edita()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'el registro no se edita ni se borra';
end;
$$;
drop trigger if exists registro_fijo on public.registro;
create trigger registro_fijo before update or delete on public.registro
  for each row execute function public._registro_no_se_edita();

-- De dónde viene el cambio: lo que una función declaró (ovi.origen) o, si no,
-- la función del servidor que llamó la app (se lee de la consulta).
create or replace function public._origen()
returns text
language plpgsql
stable
set search_path = ''
as $$
declare
  o text := nullif(current_setting('ovi.origen', true), '');
begin
  if o is not null then
    return o;
  end if;
  return coalesce((regexp_match(current_query(), 'public"?\."?(\w+)"?\s*\('))[1], 'servidor');
end;
$$;

create or replace function public._anotar(
  p_user uuid, p_slot text, p_tipo text, p_cambio numeric, p_saldo numeric,
  p_detalle text default null, p_datos jsonb default '{}'::jsonb)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.registro (user_id, slot, tipo, cambio, saldo, detalle, origen, actor, datos)
  values (p_user, p_slot, p_tipo, p_cambio, p_saldo, p_detalle, public._origen(), auth.uid(),
          coalesce(p_datos, '{}'::jsonb));
$$;
revoke execute on function public._anotar(uuid, text, text, numeric, numeric, text, jsonb)
  from public, anon, authenticated;
revoke execute on function public._origen() from public, anon, authenticated;

-- Billetera: talentos, espigas y lámparas.
create or replace function public._registrar_billetera()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ant integer;
begin
  if tg_op = 'INSERT' then
    if new.talentos <> 0 then perform public._anotar(new.user_id, new.slot, 'talentos', new.talentos, new.talentos); end if;
    if new.espigas <> 0 then perform public._anotar(new.user_id, new.slot, 'espigas', new.espigas, new.espigas); end if;
    if new.lamps <> 0 then perform public._anotar(new.user_id, new.slot, 'lamparas', new.lamps, new.lamps); end if;
    return null;
  end if;
  if new.talentos is distinct from old.talentos then
    perform public._anotar(new.user_id, new.slot, 'talentos', new.talentos - old.talentos, new.talentos);
  end if;
  if new.espigas is distinct from old.espigas then
    perform public._anotar(new.user_id, new.slot, 'espigas', new.espigas - old.espigas, new.espigas);
  end if;
  if new.lamps is distinct from old.lamps then
    perform public._anotar(new.user_id, new.slot, 'lamparas', new.lamps - old.lamps, new.lamps);
  end if;
  return null;
end;
$$;
drop trigger if exists wallets_registro on public.wallets;
create trigger wallets_registro after insert or update on public.wallets
  for each row execute function public._registrar_billetera();

-- Accesorios: cada unidad que entra o sale.
create or replace function public._registrar_accesorio()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform public._anotar(new.user_id, null, 'accesorio', new.qty, new.qty, new.accessory_id);
  elsif tg_op = 'DELETE' then
    perform public._anotar(old.user_id, null, 'accesorio', -old.qty, 0, old.accessory_id);
  elsif new.qty is distinct from old.qty then
    perform public._anotar(new.user_id, null, 'accesorio', new.qty - old.qty, new.qty, new.accessory_id);
  end if;
  return null;
end;
$$;
drop trigger if exists accessory_inventory_registro on public.accessory_inventory;
create trigger accessory_inventory_registro after insert or update or delete on public.accessory_inventory
  for each row execute function public._registrar_accesorio();

-- Logros ganados.
create or replace function public._registrar_logro()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._anotar(new.user_id, new.slot, 'logro', new.premio, null, new.logro,
    jsonb_build_object('regalo', new.regalo));
  return null;
end;
$$;
drop trigger if exists logros_ganados_registro on public.logros_ganados;
create trigger logros_ganados_registro after insert on public.logros_ganados
  for each row execute function public._registrar_logro();

-- Paradas hechas (con sus estrellas) y zonas reclamadas.
create or replace function public._registrar_parada()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' or new.estrellas is distinct from old.estrellas then
    perform public._anotar(new.user_id, new.slot, 'parada',
      new.estrellas - case when tg_op = 'INSERT' then 0 else coalesce(old.estrellas, 0) end,
      new.estrellas, new.zona || ':' || new.parada,
      jsonb_build_object('zona', new.zona, 'parada', new.parada, 'estrellas', new.estrellas));
  end if;
  return null;
end;
$$;
drop trigger if exists map_paradas_hechas_registro on public.map_paradas_hechas;
create trigger map_paradas_hechas_registro after insert or update on public.map_paradas_hechas
  for each row execute function public._registrar_parada();

create or replace function public._registrar_zona()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._anotar(new.user_id, new.slot, 'zona', 1, null, new.zone::text);
  return null;
end;
$$;
drop trigger if exists zone_claims_registro on public.zone_claims;
create trigger zone_claims_registro after insert on public.zone_claims
  for each row execute function public._registrar_zona();

-- Cada partida: cuándo empezó, cuándo terminó, qué dio.
create or replace function public._registrar_jugada()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform public._anotar(new.user_id, new.slot, 'jugada', null, null,
      new.kind || ':' || coalesce(new.game, ''),
      jsonb_build_object('fase', 'inicio', 'jugada', new.id));
  elsif old.finished_at is null and new.finished_at is not null then
    perform public._anotar(new.user_id, new.slot, 'jugada', new.puntos, null,
      new.kind || ':' || coalesce(new.game, ''),
      jsonb_build_object('fase', 'fin', 'jugada', new.id,
        'espigas', new.got_espigas, 'talentos', new.got_talentos, 'lamparas', new.got_lamps,
        'puntos', new.puntos, 'datos', new.datos));
  end if;
  return null;
end;
$$;
drop trigger if exists plays_registro on public.plays;
create trigger plays_registro after insert or update on public.plays
  for each row execute function public._registrar_jugada();

-- Récords de minijuegos.
create or replace function public._registrar_record()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' or new.record is distinct from old.record then
    perform public._anotar(new.user_id, new.slot, 'record',
      new.record - case when tg_op = 'INSERT' then 0 else coalesce(old.record, 0) end,
      new.record, new.juego);
  end if;
  return null;
end;
$$;
drop trigger if exists minijuego_puntajes_registro on public.minijuego_puntajes;
create trigger minijuego_puntajes_registro after insert or update on public.minijuego_puntajes
  for each row execute function public._registrar_record();

-- Los disparadores no se llaman de afuera.
revoke execute on function public._registrar_billetera() from public, anon, authenticated;
revoke execute on function public._registrar_accesorio() from public, anon, authenticated;
revoke execute on function public._registrar_logro() from public, anon, authenticated;
revoke execute on function public._registrar_parada() from public, anon, authenticated;
revoke execute on function public._registrar_zona() from public, anon, authenticated;
revoke execute on function public._registrar_jugada() from public, anon, authenticated;
revoke execute on function public._registrar_record() from public, anon, authenticated;

-- Lo que ya había: se anota con su fecha real y el origen «historico» (el
-- servidor no guardaba de dónde salió cada cosa).
insert into public.registro (creado, user_id, slot, tipo, cambio, saldo, detalle, origen, datos)
select got_at, user_id, null, 'accesorio', qty, qty, accessory_id, 'historico', '{}'::jsonb
  from public.accessory_inventory;
insert into public.registro (creado, user_id, slot, tipo, cambio, saldo, detalle, origen, datos)
select ganado, user_id, slot, 'logro', premio, null, logro, 'historico', jsonb_build_object('regalo', regalo)
  from public.logros_ganados;
insert into public.registro (creado, user_id, slot, tipo, cambio, saldo, detalle, origen, datos)
select hecha_en, user_id, slot, 'parada', estrellas, estrellas, zona || ':' || parada, 'historico',
       jsonb_build_object('zona', zona, 'parada', parada, 'estrellas', estrellas)
  from public.map_paradas_hechas;
insert into public.registro (creado, user_id, slot, tipo, cambio, saldo, detalle, origen)
select claimed_at, user_id, slot, 'zona', 1, null, zone::text, 'historico'
  from public.zone_claims;
insert into public.registro (creado, user_id, slot, tipo, cambio, saldo, detalle, origen, datos)
select finished_at, user_id, slot, 'jugada', puntos, null, kind || ':' || coalesce(game, ''), 'historico',
       jsonb_build_object('fase', 'fin', 'jugada', id, 'espigas', got_espigas,
                          'talentos', got_talentos, 'lamparas', got_lamps, 'puntos', puntos, 'datos', datos)
  from public.plays where finished_at is not null;

-- Para el administrador: el registro de un jugador y su resumen por origen.
create or replace function public.registro_de(
  p_email text, p_desde timestamptz default null, p_tipo text default null, p_limite integer default 200)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when not public._es_admin() then '[]'::jsonb else coalesce((
    select jsonb_agg(to_jsonb(r) order by r.id desc)
      from (
        select g.id, g.creado, g.slot, g.tipo, g.cambio, g.saldo, g.detalle, g.origen, g.datos
          from public.registro g
          join auth.users u on u.id = g.user_id and lower(u.email) = lower(p_email)
         where (p_desde is null or g.creado >= p_desde)
           and (p_tipo is null or g.tipo = p_tipo)
         order by g.id desc
         limit least(greatest(p_limite, 1), 2000)) r), '[]'::jsonb)
  end;
$$;

create or replace function public.registro_resumen(p_email text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when not public._es_admin() then '[]'::jsonb else coalesce((
    select jsonb_agg(jsonb_build_object('tipo', x.tipo, 'origen', x.origen,
                                        'veces', x.veces, 'total', x.total, 'primera', x.primera, 'ultima', x.ultima)
                     order by x.tipo, x.origen)
      from (
        select g.tipo, g.origen, count(*) as veces, sum(g.cambio) as total,
               min(g.creado) as primera, max(g.creado) as ultima
          from public.registro g
          join auth.users u on u.id = g.user_id and lower(u.email) = lower(p_email)
         group by g.tipo, g.origen) x), '[]'::jsonb)
  end;
$$;
revoke all on function public.registro_de(text, timestamptz, text, integer) from public, anon;
revoke all on function public.registro_resumen(text) from public, anon;
grant execute on function public.registro_de(text, timestamptz, text, integer) to authenticated;
grant execute on function public.registro_resumen(text) to authenticated;
