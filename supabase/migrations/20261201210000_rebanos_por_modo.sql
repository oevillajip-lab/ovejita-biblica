-- Rebaños que no se pierden:
--  * Un rebaño por modo (niños y mayores): cambiar de edad ya no saca a
--    nadie de su rebaño. Al volver a un modo, se encuentra el suyo intacto,
--    igual que la partida.
--  * Si el pastor borra su cuenta o sale, el mando pasa al miembro más
--    antiguo. Un rebaño solo se borra cuando sale su último miembro.
--  * Quien se va deja de sumar sus perlas (se restan en un solo lugar).

-- Membresía por grupo de edad.
alter table public.rebano_miembros add column grupo text;
update public.rebano_miembros m set grupo = r.grupo from public.rebanos r where r.id = m.rebano_id;
alter table public.rebano_miembros alter column grupo set not null;
alter table public.rebano_miembros drop constraint rebano_miembros_user_id_key;
alter table public.rebano_miembros add constraint rebano_miembros_user_grupo unique (user_id, grupo);

-- El grupo del miembro es siempre el del rebaño.
create or replace function public._rebano_miembro_grupo()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.grupo := (select grupo from public.rebanos where id = new.rebano_id);
  return new;
end;
$$;
revoke execute on function public._rebano_miembro_grupo() from public, anon, authenticated;
create trigger rebano_miembros_grupo before insert on public.rebano_miembros
  for each row execute function public._rebano_miembro_grupo();

-- Mi rebaño es el de mi modo actual.
create or replace function public._rebano_de(p_user uuid)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select rebano_id from public.rebano_miembros
  where user_id = p_user and grupo = public._grupo_edad(p_user);
$$;
revoke execute on function public._rebano_de(uuid) from public, anon, authenticated;

-- Cambiar de edad ya no saca del rebaño.
drop trigger profiles_rebano on public.profiles;
drop function public._rebano_al_cambiar_edad();

-- El pastor puede borrar su cuenta sin borrar el rebaño.
alter table public.rebanos alter column dueno drop not null;
alter table public.rebanos drop constraint rebanos_dueno_fkey;
alter table public.rebanos add constraint rebanos_dueno_fkey
  foreign key (dueno) references auth.users (id) on delete set null;

-- Cuando alguien deja un rebaño (sale, lo sacan o borra su cuenta): sus
-- perlas dejan de contar, el mando pasa al más antiguo si hacía falta y,
-- si no queda nadie, el rebaño se borra.
create or replace function public._rebano_tras_salida()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rebanos;
  heredero uuid;
begin
  select * into r from public.rebanos where id = old.rebano_id for update;
  if not found then
    return old;
  end if;
  if not exists (select 1 from public.rebano_miembros where rebano_id = r.id) then
    delete from public.rebanos where id = r.id;
    return old;
  end if;
  if r.dueno is null or r.dueno = old.user_id
     or not exists (select 1 from public.rebano_miembros where rebano_id = r.id and user_id = r.dueno) then
    select user_id into heredero from public.rebano_miembros
      where rebano_id = r.id order by unido, user_id limit 1;
  end if;
  update public.rebanos set
    perlas = greatest(0, perlas - old.perlas),
    dueno = coalesce(heredero, dueno)
  where id = r.id;
  return old;
end;
$$;
revoke execute on function public._rebano_tras_salida() from public, anon, authenticated;
create trigger rebano_miembros_salida after delete on public.rebano_miembros
  for each row execute function public._rebano_tras_salida();

-- Si el pastor borró su cuenta (dueno quedó vacío), el mando pasa.
create or replace function public._rebano_sin_pastor()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.dueno is null then
    new.dueno := (select user_id from public.rebano_miembros
                  where rebano_id = new.id order by unido, user_id limit 1);
  end if;
  return new;
end;
$$;
revoke execute on function public._rebano_sin_pastor() from public, anon, authenticated;
create trigger rebanos_sin_pastor before update of dueno on public.rebanos
  for each row execute function public._rebano_sin_pastor();

-- Salir de un rebaño: lo demás lo hace el disparador.
drop function public._rebano_quitar(uuid);
create or replace function public._rebano_quitar(p_user uuid, p_rebano bigint)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.rebano_miembros where user_id = p_user and rebano_id = p_rebano;
$$;
revoke execute on function public._rebano_quitar(uuid, bigint) from public, anon, authenticated;

create or replace function public.rebano_salir()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  reb bigint := public._rebano_de(auth.uid());
begin
  if reb is null then
    return jsonb_build_object('ok', false, 'reason', 'sin_rebano');
  end if;
  perform public._rebano_quitar(auth.uid(), reb);
  return jsonb_build_object('ok', true);
end;
$$;

-- El pastor saca a un miembro o le pasa el mando (aunque ese miembro esté
-- jugando en el otro modo en este momento).
create or replace function public.rebano_sacar(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  reb bigint := public._rebano_de(auth.uid());
begin
  if reb is null or p_user = auth.uid()
     or (select dueno from public.rebanos where id = reb) is distinct from auth.uid()
     or not exists (select 1 from public.rebano_miembros where rebano_id = reb and user_id = p_user) then
    return jsonb_build_object('ok', false, 'reason', 'no_puedes');
  end if;
  perform public._rebano_quitar(p_user, reb);
  return jsonb_build_object('ok', true);
end;
$$;

create or replace function public.rebano_pasar_mando(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  reb bigint := public._rebano_de(auth.uid());
begin
  if reb is null or (select dueno from public.rebanos where id = reb) is distinct from auth.uid()
     or not exists (select 1 from public.rebano_miembros where rebano_id = reb and user_id = p_user) then
    return jsonb_build_object('ok', false, 'reason', 'no_puedes');
  end if;
  update public.rebanos set dueno = p_user where id = reb;
  return jsonb_build_object('ok', true);
end;
$$;
