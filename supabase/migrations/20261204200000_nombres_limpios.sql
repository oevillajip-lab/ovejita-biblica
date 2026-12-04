-- Nombres sin palabras feas: jugador, ovejita y rebaño. Las listas viven en
-- tablas (se editan desde Supabase sin compilar): palabras_prohibidas y
-- palabras_permitidas (excepciones como «computadora», que contiene otra).
-- Se compara sin tildes, sin espacios ni signos, con números leídos como
-- letras (p3rr4 = perra) y con letras estiradas recogidas (puuuta = puta).

create table if not exists public.palabras_prohibidas (
  palabra text primary key check (length(trim(palabra)) >= 3)
);
create table if not exists public.palabras_permitidas (
  palabra text primary key check (length(trim(palabra)) >= 3)
);
alter table public.palabras_prohibidas enable row level security;
alter table public.palabras_permitidas enable row level security;
revoke all on public.palabras_prohibidas, public.palabras_permitidas from anon, authenticated;

insert into public.palabras_prohibidas (palabra) values
  -- castellano
  ('puta'), ('puto'), ('putito'), ('putita'), ('mierda'), ('carajo'), ('joder'), ('cabron'), ('pendejo'),
  ('boludo'), ('pelotudo'), ('culiao'), ('culiado'), ('culo'), ('pija'), ('verga'),
  ('pene'), ('vagina'), ('tetas'), ('chupame'), ('chupala'), ('mamaguevo'),
  ('maricon'), ('marica'), ('trolo'), ('zorra'), ('perra'), ('cagon'), ('cagar'),
  ('cagada'), ('idiota'), ('estupido'), ('imbecil'), ('tarado'), ('mogolico'),
  ('retrasado'), ('subnormal'), ('chingar'), ('chingada'), ('follar'), ('porno'),
  ('violador'), ('violar'), ('nazi'), ('hitler'), ('satanas'), ('marihuana'),
  ('cocaina'), ('hdp'), ('ctm'), ('conchatumadre'), ('malparido'), ('gonorrea'),
  -- guaraní / Paraguay
  ('rakore'), ('tembo'), ('kuraku'), ('tarova'),
  -- inglés
  ('fuck'), ('shit'), ('bitch'), ('dick'), ('pussy'), ('asshole'), ('bastard'),
  ('nigga'), ('nigger'), ('faggot'), ('cunt'), ('whore'), ('slut'), ('porn'),
  ('penis'), ('sexy')
on conflict do nothing;

insert into public.palabras_permitidas (palabra) values
  ('computadora'), ('computo'), ('disputa'), ('disputo'), ('reputacion'), ('reputa'),
  ('imputa'), ('imputo'), ('diputado'), ('diputada'), ('putativo'),
  ('ridiculo'), ('vehiculo'), ('articulo'), ('calculo'), ('pijama'), ('penelope'),
  ('vergara'), ('maricarmen'), ('dickens'), ('escupe')
on conflict do nothing;

-- Texto para comparar. p_estirado: si true, deja hasta dos letras iguales
-- seguidas (perra sigue siendo perra); si false, las junta en una
-- (puuuta = puta).
create or replace function public._texto_comparable(p text, p_dobles boolean)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when p_dobles
    then regexp_replace(t, '(.)\1\1+', '\1\1', 'g')
    else regexp_replace(t, '(.)\1+', '\1', 'g') end
  from (select regexp_replace(
          translate(lower(coalesce(p, '')),
                    'áéíóúüàèìòùâêîôûäëïö0134578@$|!',
                    'aeiouuaeiouaeiouaeiooieastbasii'),
          '[^a-zñ]', '', 'g') as t) x;
$$;

-- ¿Se puede usar como nombre? (no contiene ninguna palabra prohibida).
create or replace function public._nombre_limpio(p text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  simple text := public._texto_comparable(p, false);
  dobles text := public._texto_comparable(p, true);
  w text;
begin
  if coalesce(p, '') ~ '666' then
    return false;
  end if;
  -- Las excepciones se sacan antes de buscar.
  for w in select public._texto_comparable(palabra, true) from public.palabras_permitidas loop
    dobles := replace(dobles, w, '');
    simple := replace(simple, public._texto_comparable(w, false), '');
  end loop;
  for w in select public._texto_comparable(palabra, true) from public.palabras_prohibidas loop
    -- Sin letras dobles se busca en la versión juntada; con dobles, tal cual.
    if (w = public._texto_comparable(w, false) and position(w in simple) > 0)
       or position(w in dobles) > 0 then
      return false;
    end if;
  end loop;
  return true;
end;
$$;
revoke execute on function public._nombre_limpio(text) from public, anon, authenticated;

-- Nombre de jugador: la regla de siempre más sin palabras feas.
create or replace function public._nombre_valido(p text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p ~ '^[A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ_-]{3,20}$' and public._nombre_limpio(p);
$$;

update public.mensajes_servidor
  set texto = 'Usa de 3 a 20 letras o números, sin espacios y sin palabras feas. Puedes usar - y _.'
  where motivo = 'nombre_invalido';
insert into public.mensajes_servidor (motivo, texto) values
  ('nombre_feo', 'Ese nombre no se puede usar. Elige uno bonito.')
on conflict (motivo) do update set texto = excluded.texto;

-- Para la app: ¿sirve este nombre para la ovejita o un rebaño?
create or replace function public.nombre_limpio(p_nombre text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when public._nombre_limpio(p_nombre)
    then jsonb_build_object('ok', true)
    else jsonb_build_object('ok', false, 'reason', 'nombre_feo') end;
$$;
revoke execute on function public.nombre_limpio(text) from public, anon;
grant execute on function public.nombre_limpio(text) to authenticated;

-- Ovejita: un nombre feo no se guarda; queda «Ovi» (así no falla ninguna
-- versión de la app; la nueva avisa antes de guardar).
create or replace function public._mascota_nombre_limpio()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not public._nombre_limpio(new.name) then
    new.name := 'Ovi';
  end if;
  return new;
end;
$$;
drop trigger if exists mascots_nombre_limpio on public.mascots;
create trigger mascots_nombre_limpio before insert or update of name on public.mascots
  for each row execute function public._mascota_nombre_limpio();

-- Rebaño: se rechaza con su motivo; y por cualquier otro camino, tampoco.
create or replace function public._rebano_nombre_limpio()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not public._nombre_limpio(new.nombre) then
    raise exception 'nombre_feo' using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
drop trigger if exists rebanos_nombre_limpio on public.rebanos;
create trigger rebanos_nombre_limpio before insert or update of nombre on public.rebanos
  for each row execute function public._rebano_nombre_limpio();

create or replace function public.rebano_crear(p_nombre text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_nombre text := left(regexp_replace(trim(coalesce(p_nombre, '')), '\s+', ' ', 'g'), 24);
  v_grupo text := public._grupo_edad(auth.uid());
  nuevo bigint;
begin
  if me is null or v_grupo is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  if public._rebano_de(me) is not null then
    return jsonb_build_object('ok', false, 'reason', 'ya_tienes');
  end if;
  if length(v_nombre) < 3 then
    return jsonb_build_object('ok', false, 'reason', 'nombre_corto');
  end if;
  if not public._nombre_limpio(v_nombre) then
    return jsonb_build_object('ok', false, 'reason', 'nombre_feo');
  end if;
  if exists (select 1 from public.rebanos x where x.grupo = v_grupo and lower(x.nombre) = lower(v_nombre)) then
    return jsonb_build_object('ok', false, 'reason', 'nombre_usado');
  end if;
  insert into public.rebanos (nombre, codigo, grupo, dueno)
  values (v_nombre, public._rebano_codigo(), v_grupo, me) returning id into nuevo;
  insert into public.rebano_miembros (rebano_id, user_id) values (nuevo, me);
  delete from public.rebano_invitaciones where user_id = me;
  return jsonb_build_object('ok', true, 'id', nuevo);
end;
$$;

-- Lo que ya estaba: la ovejita pasa a «Ovi», el rebaño a «Rebaño <código>»
-- y el jugador queda sin nombre (la app le pide uno nuevo al entrar y ese
-- primer nombre no gasta su único cambio).
update public.mascots set name = 'Ovi' where not public._nombre_limpio(name);
update public.rebanos set nombre = 'Rebaño ' || codigo where not public._nombre_limpio(nombre);
update public.profiles set display_name = null where display_name is not null and not public._nombre_limpio(display_name);
