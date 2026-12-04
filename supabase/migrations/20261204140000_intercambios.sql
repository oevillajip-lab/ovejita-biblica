-- Intercambios de accesorios entre amigos (todo configurable en app_config
-- 'intercambios'):
--   1. A ofrece un objeto a un amigo (a cambio de algo o de regalo). El
--      servidor le avisa si el amigo ya lo tiene, pero puede ofrecerlo igual.
--   2. B acepta el regalo, contraofrece un objeto de la misma sección o
--      rechaza.
--   3. A acepta o rechaza la contraoferta. Al aceptar, el servidor cruza los
--      objetos en un solo paso, revisando que los dos sigan teniéndolos.
-- Nadie ve el armario del otro: solo «lo tiene / no lo tiene».

insert into public.app_config (key, value) values ('intercambios', '{
  "_ayuda": "Intercambios entre amigos. activo: encendido. solo_repetidos: solo se ofrece lo que se tiene 2 o más veces. regalar: se puede dar sin pedir nada. secciones: las que se pueden intercambiar (vacío = todas menos estante). por_dia: ofertas por día por jugador. horas: para responder antes de que venza. misma_edad: niños con niños y mayores con mayores.",
  "activo": true, "solo_repetidos": true, "regalar": true, "secciones": [],
  "por_dia": 5, "horas": 48, "misma_edad": true}'::jsonb)
on conflict (key) do nothing;

create table public.intercambios (
  id bigint generated always as identity primary key,
  de uuid not null references auth.users (id) on delete cascade,
  para uuid not null references auth.users (id) on delete cascade,
  ofrece text not null references public.accessory_catalog (id) on delete cascade,
  pide text references public.accessory_catalog (id) on delete cascade,
  regalo boolean not null default false,
  estado text not null default 'ofrecido'
    check (estado in ('ofrecido', 'contraoferta', 'hecho', 'rechazado', 'cancelado', 'vencido', 'fallido')),
  creado timestamptz not null default now(),
  actualizado timestamptz not null default now(),
  vence timestamptz not null,
  check (de <> para)
);
create index intercambios_para on public.intercambios (para, estado);
create index intercambios_de on public.intercambios (de, estado);
alter table public.intercambios enable row level security;
create policy "intercambios: los dos lo ven" on public.intercambios
  for select to authenticated using (auth.uid() in (de, para));

create or replace function public._intercambio_cfg()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select value from public.app_config where key = 'intercambios'), '{}'::jsonb);
$$;

-- ¿Se puede intercambiar este objeto (por su sección)?
create or replace function public._intercambio_seccion_ok(p_obj text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.accessory_catalog c
    where c.id = p_obj and c.enabled and c.lugar <> 'estante'
      and (jsonb_array_length(coalesce(public._intercambio_cfg() -> 'secciones', '[]')) = 0
           or public._intercambio_cfg() -> 'secciones' ? c.lugar));
$$;

-- Cuántas copias hacen falta para ofrecer un objeto.
create or replace function public._intercambio_minimo()
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select case when coalesce((public._intercambio_cfg() ->> 'solo_repetidos')::boolean, true) then 2 else 1 end;
$$;

create or replace function public._cuantos(p_user uuid, p_obj text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select qty from public.accessory_inventory where user_id = p_user and accessory_id = p_obj), 0);
$$;

create or replace function public._grupo_edad(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case when p.age_group in ('teens_12_17', 'adults') then 'mayores' else 'ninos' end
  from public.profiles p where p.user_id = p_user;
$$;

-- Vence lo que pasó de su hora.
create or replace function public._intercambios_vencer()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.intercambios set estado = 'vencido', actualizado = now()
  where estado in ('ofrecido', 'contraoferta') and vence < now();
$$;

-- Un objeto pasa de un jugador a otro (una copia). Si se queda sin
-- ninguna, se lo saca de lo puesto; la fila queda en 0 (no se borra) para
-- que lo libre no se le vuelva a regalar solo.
create or replace function public._pasar_objeto(p_de uuid, p_para uuid, p_obj text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.accessory_inventory set qty = greatest(qty - 1, 0)
  where user_id = p_de and accessory_id = p_obj;
  if public._cuantos(p_de, p_obj) <= 0 then
    update public.mascots m set equipped_accessories = (
      select coalesce(jsonb_object_agg(e.key, e.value), '{}'::jsonb)
      from jsonb_each_text(m.equipped_accessories) e where e.value <> p_obj)
    where m.user_id = p_de;
  end if;
  insert into public.accessory_inventory as inv (user_id, accessory_id, qty) values (p_para, p_obj, 1)
  on conflict (user_id, accessory_id) do update set qty = inv.qty + 1;
end;
$$;

create or replace function public._intercambio_avisar(p_user uuid, p_titulo text, p_cuerpo text, p_id bigint)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.notificaciones (user_id, titulo, cuerpo, datos)
  values (p_user, p_titulo, p_cuerpo,
          jsonb_build_object('type', 'intercambio', 'ir', 'intercambios', 'intercambio_id', p_id::text));
$$;

-- Amigos a quienes se les puede ofrecer el objeto, con «ya lo tiene».
create or replace function public.intercambio_amigos(p_obj text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'user_id', p.user_id, 'nombre', p.display_name, 'color', p.avatar_color,
    'personaje', coalesce(m.character_id, 'ovejita'),
    'lo_tiene', public._cuantos(p.user_id, p_obj) > 0) order by p.display_name), '[]'::jsonb)
  from public.friendships f
  join public.profiles p on p.user_id = case when f.requester = auth.uid() then f.addressee else f.requester end
  left join public.mascots m on m.user_id = p.user_id
  where f.status = 'accepted' and auth.uid() in (f.requester, f.addressee)
    and (not coalesce((public._intercambio_cfg() ->> 'misma_edad')::boolean, true)
         or public._grupo_edad(p.user_id) = public._grupo_edad(auth.uid()));
$$;

create or replace function public.intercambio_ofrecer(p_para uuid, p_obj text, p_regalo boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._intercambio_cfg();
  me uuid := auth.uid();
  nuevo public.intercambios;
  nombre text;
  obj text;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if not coalesce((cfg ->> 'activo')::boolean, false) then
    return jsonb_build_object('ok', false, 'reason', 'intercambio_apagado');
  end if;
  if p_regalo and not coalesce((cfg ->> 'regalar')::boolean, true) then
    return jsonb_build_object('ok', false, 'reason', 'intercambio_sin_regalos');
  end if;
  if not public.are_friends(me, p_para) then
    return jsonb_build_object('ok', false, 'reason', 'no_son_amigos');
  end if;
  if coalesce((cfg ->> 'misma_edad')::boolean, true)
     and public._grupo_edad(me) is distinct from public._grupo_edad(p_para) then
    return jsonb_build_object('ok', false, 'reason', 'intercambio_edad');
  end if;
  if not public._intercambio_seccion_ok(p_obj) then
    return jsonb_build_object('ok', false, 'reason', 'intercambio_seccion');
  end if;
  if public._cuantos(me, p_obj) < public._intercambio_minimo() then
    return jsonb_build_object('ok', false, 'reason', 'intercambio_sin_repetido');
  end if;
  if (select count(*) from public.intercambios
      where de = me and creado > now() - interval '1 day') >= coalesce((cfg ->> 'por_dia')::integer, 5) then
    return jsonb_build_object('ok', false, 'reason', 'intercambio_tope');
  end if;
  perform public._intercambios_vencer();
  if exists (select 1 from public.intercambios
             where de = me and para = p_para and ofrece = p_obj and estado in ('ofrecido', 'contraoferta')) then
    return jsonb_build_object('ok', false, 'reason', 'intercambio_ya_ofrecido');
  end if;
  insert into public.intercambios (de, para, ofrece, regalo, vence)
  values (me, p_para, p_obj, coalesce(p_regalo, false),
          now() + make_interval(hours => greatest(coalesce((cfg ->> 'horas')::integer, 48), 1)))
  returning * into nuevo;
  select display_name into nombre from public.profiles where user_id = me;
  select c.nombre into obj from public.accessory_catalog c where c.id = p_obj;
  perform public._intercambio_avisar(p_para,
    case when nuevo.regalo then '¡' || coalesce(nombre, 'Un amigo') || ' te quiere regalar algo!'
         else coalesce(nombre, 'Un amigo') || ' te ofrece un intercambio' end,
    coalesce(obj, 'Un objeto') || '. Entra para verlo.', nuevo.id);
  return jsonb_build_object('ok', true, 'id', nuevo.id);
end;
$$;

-- Lo que el que recibe puede dar a cambio: sus objetos de la misma sección
-- (con las copias que pide la regla), con «ya lo tiene» del que ofrece.
create or replace function public.intercambio_opciones(p_id bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', c.id, 'nombre', c.nombre,
    'imagen', coalesce(nullif(c.datos ->> 'sola', ''), c.imagen),
    'lo_tiene', public._cuantos(t.de, c.id) > 0) order by c.sort, c.nombre), '[]'::jsonb)
  from public.intercambios t
  join public.accessory_catalog o on o.id = t.ofrece
  join public.accessory_inventory i on i.user_id = t.para and i.qty >= public._intercambio_minimo()
  join public.accessory_catalog c on c.id = i.accessory_id and c.lugar = o.lugar and c.enabled
  where t.id = p_id and t.para = auth.uid() and t.estado = 'ofrecido' and c.id <> t.ofrece;
$$;

-- Cruza los objetos (o entrega el regalo). Si alguno ya no tiene lo suyo,
-- queda «fallido» y nadie pierde nada.
create or replace function public._intercambio_hacer(t public.intercambios)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  minimo integer := public._intercambio_minimo();
begin
  -- Orden fijo de bloqueo: así dos intercambios al mismo tiempo no se trancan.
  perform 1 from public.accessory_inventory
  where user_id in (t.de, t.para) and accessory_id in (t.ofrece, coalesce(t.pide, t.ofrece))
  order by user_id, accessory_id for update;
  if public._cuantos(t.de, t.ofrece) < minimo
     or (t.pide is not null and public._cuantos(t.para, t.pide) < minimo) then
    update public.intercambios set estado = 'fallido', actualizado = now() where id = t.id;
    return jsonb_build_object('ok', false, 'reason', 'intercambio_ya_no_esta');
  end if;
  perform public._pasar_objeto(t.de, t.para, t.ofrece);
  if t.pide is not null then
    perform public._pasar_objeto(t.para, t.de, t.pide);
  end if;
  update public.intercambios set estado = 'hecho', actualizado = now() where id = t.id;
  perform public._intercambio_avisar(t.de, '¡Intercambio hecho!', 'Entra para ver lo que recibiste.', t.id);
  perform public._intercambio_avisar(t.para, '¡Intercambio hecho!', 'Entra para ver lo que recibiste.', t.id);
  return jsonb_build_object('ok', true, 'estado', 'hecho');
end;
$$;

-- El que recibe: aceptar (regalo), contraofrecer o rechazar.
create or replace function public.intercambio_responder(p_id bigint, p_accion text, p_obj text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.intercambios;
  o public.accessory_catalog;
  c public.accessory_catalog;
begin
  perform public._intercambios_vencer();
  select * into t from public.intercambios where id = p_id and para = auth.uid() for update;
  if not found or t.estado <> 'ofrecido' then
    return jsonb_build_object('ok', false, 'reason', 'intercambio_no_esta');
  end if;
  if p_accion = 'rechazar' then
    update public.intercambios set estado = 'rechazado', actualizado = now() where id = p_id;
    perform public._intercambio_avisar(t.de, 'No aceptaron tu intercambio', 'Puedes ofrecérselo a otro amigo.', t.id);
    return jsonb_build_object('ok', true, 'estado', 'rechazado');
  elsif p_accion = 'aceptar' and t.regalo then
    return public._intercambio_hacer(t);
  elsif p_accion = 'contraofrecer' then
    select * into o from public.accessory_catalog where id = t.ofrece;
    select * into c from public.accessory_catalog where id = p_obj;
    if c.id is null or c.lugar <> o.lugar or c.id = t.ofrece or not c.enabled then
      return jsonb_build_object('ok', false, 'reason', 'intercambio_seccion');
    end if;
    if public._cuantos(auth.uid(), p_obj) < public._intercambio_minimo() then
      return jsonb_build_object('ok', false, 'reason', 'intercambio_sin_repetido');
    end if;
    update public.intercambios set pide = p_obj, estado = 'contraoferta', actualizado = now(),
      vence = now() + make_interval(hours => greatest(coalesce((public._intercambio_cfg() ->> 'horas')::integer, 48), 1))
    where id = p_id;
    perform public._intercambio_avisar(t.de, 'Te respondieron el intercambio',
      'Te ofrecen ' || c.nombre || ' a cambio. Entra para aceptar o no.', t.id);
    return jsonb_build_object('ok', true, 'estado', 'contraoferta');
  end if;
  return jsonb_build_object('ok', false, 'reason', 'bad_kind');
end;
$$;

-- El que ofreció: aceptar o rechazar la contraoferta, o cancelar su oferta.
create or replace function public.intercambio_decidir(p_id bigint, p_aceptar boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.intercambios;
begin
  perform public._intercambios_vencer();
  select * into t from public.intercambios where id = p_id and de = auth.uid() for update;
  if not found or t.estado not in ('ofrecido', 'contraoferta') then
    return jsonb_build_object('ok', false, 'reason', 'intercambio_no_esta');
  end if;
  if not p_aceptar then
    update public.intercambios set estado = case when t.estado = 'ofrecido' then 'cancelado' else 'rechazado' end,
      actualizado = now() where id = p_id;
    if t.estado = 'contraoferta' then
      perform public._intercambio_avisar(t.para, 'No aceptaron tu contraoferta', 'Quizás la próxima.', t.id);
    end if;
    return jsonb_build_object('ok', true, 'estado', 'cerrado');
  end if;
  if t.estado <> 'contraoferta' then
    return jsonb_build_object('ok', false, 'reason', 'intercambio_no_esta');
  end if;
  return public._intercambio_hacer(t);
end;
$$;

-- Mis intercambios (abiertos y los de los últimos días), con nombres e
-- imágenes para mostrarlos.
create or replace function public.intercambio_lista()
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', t.id, 'estado', t.estado, 'regalo', t.regalo, 'soy', case when t.de = auth.uid() then 'de' else 'para' end,
    'vence', t.vence, 'actualizado', t.actualizado,
    'de', jsonb_build_object('user_id', t.de, 'nombre', pd.display_name, 'color', pd.avatar_color,
                             'personaje', coalesce(md.character_id, 'ovejita')),
    'para', jsonb_build_object('user_id', t.para, 'nombre', pp.display_name, 'color', pp.avatar_color,
                               'personaje', coalesce(mp.character_id, 'ovejita')),
    'ofrece', jsonb_build_object('id', o.id, 'nombre', o.nombre, 'imagen', coalesce(nullif(o.datos ->> 'sola', ''), o.imagen)),
    'pide', case when c.id is null then null else
      jsonb_build_object('id', c.id, 'nombre', c.nombre, 'imagen', coalesce(nullif(c.datos ->> 'sola', ''), c.imagen)) end)
    order by t.actualizado desc), '[]'::jsonb)
  from public.intercambios t
  join public.profiles pd on pd.user_id = t.de
  join public.profiles pp on pp.user_id = t.para
  left join public.mascots md on md.user_id = t.de
  left join public.mascots mp on mp.user_id = t.para
  join public.accessory_catalog o on o.id = t.ofrece
  left join public.accessory_catalog c on c.id = t.pide
  where auth.uid() in (t.de, t.para)
    and (t.estado in ('ofrecido', 'contraoferta') or t.actualizado > now() - interval '7 days');
$$;

revoke all on function public._intercambio_cfg() from public, anon, authenticated;
revoke all on function public._intercambio_seccion_ok(text) from public, anon, authenticated;
revoke all on function public._intercambio_minimo() from public, anon, authenticated;
revoke all on function public._cuantos(uuid, text) from public, anon, authenticated;
revoke all on function public._grupo_edad(uuid) from public, anon, authenticated;
revoke all on function public._intercambios_vencer() from public, anon, authenticated;
revoke all on function public._pasar_objeto(uuid, uuid, text) from public, anon, authenticated;
revoke all on function public._intercambio_avisar(uuid, text, text, bigint) from public, anon, authenticated;
revoke all on function public._intercambio_hacer(public.intercambios) from public, anon, authenticated;
revoke all on function public.intercambio_amigos(text) from public, anon;
revoke all on function public.intercambio_ofrecer(uuid, text, boolean) from public, anon;
revoke all on function public.intercambio_opciones(bigint) from public, anon;
revoke all on function public.intercambio_responder(bigint, text, text) from public, anon;
revoke all on function public.intercambio_decidir(bigint, boolean) from public, anon;
revoke all on function public.intercambio_lista() from public, anon;
grant execute on function public.intercambio_amigos(text) to authenticated;
grant execute on function public.intercambio_ofrecer(uuid, text, boolean) to authenticated;
grant execute on function public.intercambio_opciones(bigint) to authenticated;
grant execute on function public.intercambio_responder(bigint, text, text) to authenticated;
grant execute on function public.intercambio_decidir(bigint, boolean) to authenticated;
grant execute on function public.intercambio_lista() to authenticated;

insert into public.mensajes_servidor (motivo, texto) values
  ('intercambio_apagado', 'Los intercambios están pausados por ahora.'),
  ('intercambio_sin_regalos', 'Por ahora no se pueden hacer regalos, solo intercambios.'),
  ('no_son_amigos', 'Solo puedes intercambiar con tus amigos.'),
  ('intercambio_edad', 'Solo puedes intercambiar con jugadores de tu misma edad.'),
  ('intercambio_seccion', 'Ese objeto no se puede intercambiar.'),
  ('intercambio_sin_repetido', 'Solo puedes intercambiar objetos que tengas repetidos.'),
  ('intercambio_tope', 'Ya ofreciste muchos intercambios hoy. Prueba mañana.'),
  ('intercambio_ya_ofrecido', 'Ya le ofreciste ese objeto a ese amigo.'),
  ('intercambio_no_esta', 'Ese intercambio ya terminó.'),
  ('intercambio_ya_no_esta', 'Uno de los dos ya no tiene el objeto: el intercambio se canceló y nadie perdió nada.')
on conflict (motivo) do nothing;
