-- Datos de cada partida, para premiar hazañas sin compilar.
--
-- Hasta ahora el servidor solo recibía las estrellas, así que un logro como
-- «gana la honda sin que la piedra te toque» o «la trivia sin errar ninguno»
-- no se podía calcular. Los juegos ya cuentan esos datos (golpes, pedradas,
-- parejas, piezas…), pero solo los mandaban en modo desafío.
--
-- Ahora la app los manda también en el juego normal y en las paradas, con
-- `partida_datos`, y quedan en plays.datos. Así cualquier logro nuevo sobre
-- cualquiera de esos datos se agrega desde el servidor, sin tocar la app.
--
-- Es aditivo a propósito: no cambia la firma de finish_minigame2 ni de
-- complete_stop, así las apps ya instaladas siguen funcionando igual (solo
-- que sin mandar datos).

alter table public.plays
  add column if not exists datos jsonb not null default '{}'::jsonb;

-- Qué datos se aceptan: números, con nombre de la lista y dentro de rango.
-- Lo que no está en la lista se descarta (el teléfono no decide qué guarda
-- el servidor).
insert into public.app_config (key, value) values ('partida_datos', $${
  "claves": ["errores", "aciertos", "golpes", "pedradas", "corazones",
             "parejas", "piezas", "espigas", "perfecto", "ultima_ms",
             "tiempo_ms", "pasos", "vidas", "fallos"],
  "maximo": 100000000
}$$::jsonb)
on conflict (key) do nothing;

-- Guarda los datos de una partida propia (terminada o en curso) y revisa los
-- logros, así el premio aparece en el momento.
create or replace function public.partida_datos(p_play_id bigint, p_datos jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  sl text := public.save_slot();
  cfg jsonb := coalesce((select value from public.app_config where key = 'partida_datos'), '{}'::jsonb);
  tope numeric := coalesce((cfg ->> 'maximo')::numeric, 100000000);
  limpio jsonb := '{}'::jsonb;
  k text;
  v numeric;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_datos is null or jsonb_typeof(p_datos) <> 'object' then
    return jsonb_build_object('ok', false, 'reason', 'datos_invalidos');
  end if;
  -- Solo las claves de la lista, solo números y dentro del tope.
  for k in select jsonb_array_elements_text(coalesce(cfg -> 'claves', '[]'::jsonb))
  loop
    if p_datos ? k and jsonb_typeof(p_datos -> k) = 'number' then
      v := (p_datos ->> k)::numeric;
      if v >= 0 and v <= tope then
        limpio := limpio || jsonb_build_object(k, floor(v)::bigint);
      end if;
    end if;
  end loop;
  if limpio = '{}'::jsonb then
    return jsonb_build_object('ok', false, 'reason', 'sin_datos');
  end if;
  update public.plays p
  set datos = p.datos || limpio
  where p.id = p_play_id and p.user_id = me and p.slot = sl
    and p.started_at > now() - interval '40 minutes';
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_play');
  end if;
  return jsonb_build_object(
    'ok', true,
    'datos', limpio,
    'logros', to_jsonb(public._logros_revisar(me, sl)));
end;
$$;
revoke all on function public.partida_datos(bigint, jsonb) from public, anon;
grant execute on function public.partida_datos(bigint, jsonb) to authenticated;

-- Cuántas partidas de un juego cumplen una condición sobre sus datos: con
-- esto se arma cualquier logro de hazaña desde app_config, sin tocar la app.
-- Ejemplo: _partidas_con('honda', 'golpes', 0, 0) = partidas sin un golpe.
create or replace function public._partidas_con(
  p_user uuid, p_slot text, p_juego text, p_clave text,
  p_min numeric default null, p_max numeric default null)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from public.plays p
  where p.user_id = p_user and p.slot = p_slot
    and p.finished_at is not null
    and (p_juego = 'todos' or p.game = p_juego)
    and jsonb_typeof(p.datos -> p_clave) = 'number'
    and (p_min is null or (p.datos ->> p_clave)::numeric >= p_min)
    and (p_max is null or (p.datos ->> p_clave)::numeric <= p_max);
$$;
revoke execute on function public._partidas_con(uuid, text, text, text, numeric, numeric) from public, anon, authenticated;

-- Ninguna función interna con `security definer` se puede llamar de afuera:
-- esas sí saltean RLS. La prueba de seguridad ahora lo exige como regla
-- general, en vez de nombrar funciones a mano (así se habían escapado).
--
-- El trigger del nombre pasa a `security definer` porque llama a
-- _nombre_valido: siendo del que invoca, el permiso se le pedía al jugador y
-- había que dejar la función abierta. Solo revisa y rechaza; no escribe nada.
create or replace function public._perfil_nombre()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.display_name is not null
     and (tg_op = 'INSERT' or new.display_name is distinct from old.display_name)
     and not public._nombre_valido(new.display_name) then
    raise exception 'nombre_invalido' using errcode = 'check_violation';
  end if;
  return new;
end;
$$;

-- Un trigger no necesita que quien dispara tenga permiso de ejecutarlo.
revoke execute on function public._perfil_nombre() from public, anon, authenticated;
revoke execute on function public._nombre_valido(text) from public, anon, authenticated;
revoke execute on function public._rebano_record_disparo() from public, anon, authenticated;
-- _nivel_actual solo se llama desde tienda_lista(), que ya es definer: el
-- grant a authenticated no hacía falta.
revoke execute on function public._nivel_actual() from public, anon, authenticated;
