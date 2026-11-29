-- PIN de adulto: protege el cambio de rango de edad (y más adelante otros
-- ajustes sensibles). El PIN se guarda cifrado (bcrypt) en una tabla que la
-- app no puede leer; todo pasa por funciones del servidor.

create table public.parental_controls (
  user_id uuid primary key references auth.users (id) on delete cascade,
  pin_hash text not null,
  failed_attempts smallint not null default 0,
  locked_until timestamptz,
  updated_at timestamptz not null default now()
);

alter table public.parental_controls enable row level security;
-- Sin políticas: ni la app ni otros usuarios pueden leerla ni escribirla.
revoke all on public.parental_controls from anon, authenticated;

-- El rango de edad ya no se puede cambiar directamente desde la app:
-- solo con change_age_group (que pide el PIN si existe).
revoke update on public.profiles from authenticated;
grant update (display_name, updated_at) on public.profiles to authenticated;

-- ---------------------------------------------------------------------------
-- Estado del PIN del usuario actual
-- ---------------------------------------------------------------------------
create or replace function public.parental_pin_status()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'has_pin', exists (select 1 from public.parental_controls where user_id = auth.uid()),
    'locked_until', (select locked_until from public.parental_controls where user_id = auth.uid())
  );
$$;

-- ---------------------------------------------------------------------------
-- Crear el PIN (solo si todavía no hay uno)
-- ---------------------------------------------------------------------------
create or replace function public.set_parental_pin(new_pin text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if new_pin !~ '^[0-9]{4}$' then
    return jsonb_build_object('ok', false, 'reason', 'invalid_format');
  end if;
  if exists (select 1 from public.parental_controls where user_id = auth.uid()) then
    return jsonb_build_object('ok', false, 'reason', 'already_set');
  end if;
  insert into public.parental_controls (user_id, pin_hash)
  values (auth.uid(), extensions.crypt(new_pin, extensions.gen_salt('bf')));
  return jsonb_build_object('ok', true);
end;
$$;

-- ---------------------------------------------------------------------------
-- Cambiar el rango de edad (pide el PIN si existe; 5 errores = 10 min de bloqueo)
-- ---------------------------------------------------------------------------
create or replace function public.change_age_group(pin text, new_group public.age_group)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  ctl public.parental_controls;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select * into ctl from public.parental_controls where user_id = auth.uid() for update;

  if found then
    if ctl.locked_until is not null and ctl.locked_until > now() then
      return jsonb_build_object('ok', false, 'reason', 'locked', 'locked_until', ctl.locked_until);
    end if;
    if pin is null or extensions.crypt(pin, ctl.pin_hash) <> ctl.pin_hash then
      update public.parental_controls
        set failed_attempts = failed_attempts + 1,
            locked_until = case when failed_attempts + 1 >= 5 then now() + interval '10 minutes' end,
            updated_at = now()
        where user_id = auth.uid();
      return jsonb_build_object('ok', false, 'reason', 'wrong_pin',
                                'attempts_left', greatest(0, 4 - ctl.failed_attempts));
    end if;
    update public.parental_controls
      set failed_attempts = 0, locked_until = null, updated_at = now()
      where user_id = auth.uid();
  end if;

  update public.profiles set age_group = new_group, updated_at = now() where user_id = auth.uid();
  return jsonb_build_object('ok', true);
end;
$$;

-- ---------------------------------------------------------------------------
-- Olvidé el PIN: se puede crear uno nuevo si se inició sesión hace menos de
-- 10 minutos (así quien lo cambia tiene que conocer la cuenta del adulto).
-- ---------------------------------------------------------------------------
create or replace function public.reset_parental_pin(new_pin text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  last_login bigint;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if new_pin !~ '^[0-9]{4}$' then
    return jsonb_build_object('ok', false, 'reason', 'invalid_format');
  end if;

  select max((m ->> 'timestamp')::bigint) into last_login
  from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) as m;

  if last_login is null or last_login < extract(epoch from now())::bigint - 600 then
    return jsonb_build_object('ok', false, 'reason', 'login_required');
  end if;

  insert into public.parental_controls (user_id, pin_hash)
  values (auth.uid(), extensions.crypt(new_pin, extensions.gen_salt('bf')))
  on conflict (user_id) do update
    set pin_hash = excluded.pin_hash, failed_attempts = 0, locked_until = null, updated_at = now();
  return jsonb_build_object('ok', true);
end;
$$;

revoke execute on function public.parental_pin_status() from public, anon;
revoke execute on function public.set_parental_pin(text) from public, anon;
revoke execute on function public.change_age_group(text, public.age_group) from public, anon;
revoke execute on function public.reset_parental_pin(text) from public, anon;
grant execute on function public.parental_pin_status() to authenticated;
grant execute on function public.set_parental_pin(text) to authenticated;
grant execute on function public.change_age_group(text, public.age_group) to authenticated;
grant execute on function public.reset_parental_pin(text) to authenticated;
