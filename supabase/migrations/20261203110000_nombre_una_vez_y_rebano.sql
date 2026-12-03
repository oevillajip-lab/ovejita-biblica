-- Nombre de jugador: se elige al empezar y se puede cambiar UNA sola vez
-- (todos arrancan con su cambio disponible). Ya no se puede escribir directo
-- en la tabla: solo por cambiar_nombre, que lleva la cuenta.
-- Rebaño: el nombre no se cambia nunca (no hay función para eso) y solo el
-- pastor lo puede eliminar, cuando ya no queda nadie más.

alter table public.profiles add column nombre_cambios smallint not null default 0;

revoke update (display_name) on public.profiles from authenticated;

create or replace function public.cambiar_nombre(p_nombre text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  n text := trim(coalesce(p_nombre, ''));
  p public.profiles;
  primero boolean;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into p from public.profiles where user_id = me for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if n = coalesce(p.display_name, '') then
    return jsonb_build_object('ok', true, 'nombre', n, 'nombre_fijo', p.nombre_cambios >= 1);
  end if;
  -- El primer nombre (al crear el perfil) no gasta el cambio.
  primero := coalesce(trim(p.display_name), '') = '';
  if not primero and p.nombre_cambios >= 1 then
    return jsonb_build_object('ok', false, 'reason', 'nombre_fijo');
  end if;
  if not public._nombre_valido(n) then
    return jsonb_build_object('ok', false, 'reason', 'nombre_invalido');
  end if;
  if not public._nombre_libre(n, me) then
    return public.nombre_disponible(n) || jsonb_build_object('ok', false);
  end if;
  update public.profiles
    set display_name = n,
        nombre_cambios = nombre_cambios + case when primero then 0 else 1 end,
        updated_at = now()
    where user_id = me;
  return jsonb_build_object('ok', true, 'nombre', n, 'nombre_fijo', not primero);
end;
$$;
revoke execute on function public.cambiar_nombre(text) from public, anon;
grant execute on function public.cambiar_nombre(text) to authenticated;

-- Eliminar el rebaño: solo el pastor y solo si es el único que queda.
create or replace function public.rebano_eliminar()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rebanos;
begin
  select * into r from public.rebanos where id = public._rebano_de(me) for update;
  if me is null or not found then
    return jsonb_build_object('ok', false, 'reason', 'sin_rebano');
  end if;
  if r.dueno <> me then
    return jsonb_build_object('ok', false, 'reason', 'solo_pastor');
  end if;
  if exists (select 1 from public.rebano_miembros where rebano_id = r.id and user_id <> me) then
    return jsonb_build_object('ok', false, 'reason', 'rebano_con_miembros');
  end if;
  delete from public.rebanos where id = r.id;
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.rebano_eliminar() from public, anon;
grant execute on function public.rebano_eliminar() to authenticated;

insert into public.mensajes_servidor (motivo, texto) values
  ('nombre_fijo', 'Tu nombre ya no se puede cambiar: el único cambio ya se usó.'),
  ('rebano_con_miembros', 'Para eliminar el rebaño no tiene que quedar nadie más en él.')
on conflict (motivo) do nothing;
