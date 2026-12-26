-- Cambiar de rango de edad es empezar de nuevo, y eso incluye salir del rebaño.
--
-- Todo lo del jugador ya está separado por rango: billetera, progreso, nivel,
-- partidas, juegos desbloqueados y hasta sus perlas (la tabla perlas va por
-- jugador Y grupo). Así que cambiar de rango ya dejaba al jugador en cero y
-- volver le devolvía lo suyo. Lo único que seguía pegado a la cuenta era la
-- membresía del rebaño: un adulto que se pasaba a niño seguía ocupando su
-- lugar en el rebaño de adultos, aunque ya no le sumara nada (esa parte sí
-- estaba bien: _desafio_perla solo suma si el grupo del rebaño coincide con
-- el grupo en el que está jugando).
--
-- Ahora cambiar de rango SALE del rebaño, con las mismas consecuencias que
-- salir por decisión: las perlas que el jugador aportó se van con él y el
-- rebaño baja, que es la regla que ya existía. Libera el lugar, deja de
-- figurar en la lista y el rebaño puede llenarlo con otro.
--
-- La única diferencia con irse por decisión: se anota de qué rebaño salió, y
-- al volver a ese rango ENTRA SOLO, sin pedir permiso. Si mientras tanto el
-- rebaño se llenó o desapareció, queda sin rebaño y la anotación se borra: no
-- se le guarda el lugar a nadie.
--
-- Lo que el jugador juntó PARA el rebaño y no es perlas (las semillas de la
-- lectura, por ejemplo) se queda en el rebaño, porque eso no vive en su
-- membresía: el trigger de salida solo descuenta perlas.
--
-- Y el freno: de 7 días a 2 (48 horas) entre un cambio y otro, para que nadie
-- se la pase saltando de un rango al otro.

update public.app_config
   set value = jsonb_set(value, '{edad,dias_entre_cambios}', '2'::jsonb)
 where key = 'economia';

-- De qué rebaño salió cada jugador al cambiarse de rango, para devolverlo
-- cuando vuelva. Una fila por jugador y grupo: el rebaño de adultos y el de
-- niños se recuerdan por separado.
create table if not exists public.rebano_dormido (
  user_id uuid not null references auth.users (id) on delete cascade,
  grupo text not null,
  rebano_id bigint not null references public.rebanos (id) on delete cascade,
  desde timestamptz not null default now(),
  primary key (user_id, grupo)
);
alter table public.rebano_dormido enable row level security;
-- Nadie la toca de afuera: solo las funciones de acá, que son security definer.
revoke all on table public.rebano_dormido from public, anon, authenticated;

-- Saca al jugador de su rebaño por cambio de rango y anota a cuál volver.
create or replace function public._rebano_dormir(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_grupo text := public._grupo_edad(p_user);
  v_rebano bigint := public._rebano_de(p_user);
begin
  if v_rebano is null or v_grupo is null then
    return;
  end if;
  insert into public.rebano_dormido (user_id, grupo, rebano_id)
  values (p_user, v_grupo, v_rebano)
  on conflict (user_id, grupo) do update
    set rebano_id = excluded.rebano_id, desde = now();
  -- Salida de verdad: el trigger _rebano_tras_salida le descuenta al rebaño
  -- las perlas que este jugador había aportado y, si hace falta, le pasa el
  -- mando a otro.
  delete from public.rebano_miembros where user_id = p_user and rebano_id = v_rebano;
end;
$$;
revoke execute on function public._rebano_dormir(uuid) from public, anon, authenticated;

-- Al volver a un rango, lo devuelve a su rebaño si todavía hay lugar.
create or replace function public._rebano_despertar(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_grupo text := public._grupo_edad(p_user);
  v_rebano bigint;
begin
  select rebano_id into v_rebano from public.rebano_dormido
   where user_id = p_user and grupo = v_grupo;
  if not found then
    return;
  end if;
  -- Un solo intento. Si el rebaño se llenó, desapareció o el jugador ya entró
  -- a otro, queda sin rebaño: no se le guarda el lugar a nadie.
  perform public._rebano_entrar(p_user, v_rebano);
  delete from public.rebano_dormido where user_id = p_user and grupo = v_grupo;
end;
$$;
revoke execute on function public._rebano_despertar(uuid) from public, anon, authenticated;

-- change_age_group: igual que antes (PIN de los padres, bloqueo por intentos
-- fallidos, espera entre cambios), más dormir el rebaño viejo y despertar el
-- del rango al que vuelve.
create or replace function public.change_age_group(pin text, new_group age_group)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  ctl public.parental_controls;
  p public.profiles;
  tester boolean := public.is_tester();
  espera interval := make_interval(days => public._eco('{edad,dias_entre_cambios}', 7)::integer);
  con_pin boolean;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into p from public.profiles where user_id = auth.uid() for update;
  if p.age_group = new_group then
    return jsonb_build_object('ok', true);
  end if;
  select * into ctl from public.parental_controls where user_id = auth.uid() for update;
  con_pin := found;
  if con_pin then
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
  elsif not tester
        and p.created_at < now() - make_interval(hours => public._eco('{edad,horas_sin_pin}', 24)::integer) then
    return jsonb_build_object('ok', false, 'reason', 'pin_requerido');
  end if;
  if not tester and p.edad_cambiada is not null and p.edad_cambiada > now() - espera then
    return jsonb_build_object('ok', false, 'reason', 'espera', 'libre_desde', p.edad_cambiada + espera);
  end if;
  if con_pin then
    update public.parental_controls
      set failed_attempts = 0, locked_until = null, updated_at = now()
      where user_id = auth.uid();
  end if;
  -- Sale del rebaño del rango que deja, anotando a cuál volver.
  perform public._rebano_dormir(auth.uid());
  update public.profiles
    set age_group = new_group, updated_at = now(),
        edad_cambiada = case when p.created_at < now() - interval '1 hour' then now() end
    where user_id = auth.uid();
  -- Y si ya había estado en este rango, vuelve a su rebaño si hay lugar.
  perform public._rebano_despertar(auth.uid());
  return jsonb_build_object('ok', true);
end;
$function$;
revoke execute on function public.change_age_group(text, age_group) from public, anon;
grant execute on function public.change_age_group(text, age_group) to authenticated;

-- El aviso de la espera, escrito, no un código suelto.
insert into public.mensajes_servidor (motivo, texto) values
  ('espera', 'Cambiaste de edad hace poco. Vas a poder cambiar de nuevo en 48 horas.')
on conflict (motivo) do update set texto = excluded.texto;
